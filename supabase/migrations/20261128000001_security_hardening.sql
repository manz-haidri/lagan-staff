-- Restrict API privileges inherited from legacy setup scripts.
REVOKE CREATE ON SCHEMA public FROM PUBLIC, anon, authenticated;
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public FROM PUBLIC, anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM anon, authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.businesses, public.jobs, public.user_roles, public.worker_profiles FROM PUBLIC, anon, authenticated;
DROP POLICY IF EXISTS businesses_select_all ON public.businesses;
DROP POLICY IF EXISTS businesses_select_policy ON public.businesses;
CREATE POLICY businesses_select_policy ON public.businesses FOR SELECT TO authenticated USING (
  created_by = auth.uid() OR verification_status = 'verified' OR public.is_admin_user()
  OR EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = businesses.id AND bm.user_id = auth.uid())
);
DROP POLICY IF EXISTS businesses_insert_owner ON public.businesses;
DROP POLICY IF EXISTS businesses_update_owner ON public.businesses;
DROP POLICY IF EXISTS jobs_insert_owner ON public.jobs;
DROP POLICY IF EXISTS jobs_update_owner ON public.jobs;
DROP POLICY IF EXISTS worker_selfies_update_own ON storage.objects;
CREATE OR REPLACE FUNCTION public.is_admin_user()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = auth.uid() AND ur.role = 'admin'
  ) OR EXISTS (
    SELECT 1 FROM public.admin_users au
    WHERE (au.user_id = auth.uid() OR (au.user_id IS NULL AND EXISTS (SELECT 1 FROM auth.users u WHERE u.id = auth.uid() AND u.email_confirmed_at IS NOT NULL AND u.email = au.email)))
      AND au.is_active = TRUE
  );
$$;
CREATE OR REPLACE FUNCTION public.complete_worker_onboarding(
  p_full_name TEXT,
  p_locality TEXT,
  p_pincode TEXT,
  p_latitude NUMERIC,
  p_longitude NUMERIC,
  p_selfie_path TEXT,
  p_skill_ids UUID[],
  p_custom_skill TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, storage, pg_temp
AS $$
DECLARE
  v_uid UUID;
  v_clean_name TEXT;
  v_clean_locality TEXT;
  v_clean_pincode TEXT;
  v_worker_role public.app_role;
  v_worker_profile_id UUID;
  v_verified boolean;
  v_status public.worker_status;
  v_skill_id UUID;
BEGIN
  -- 1. Check Caller Authentication
  v_uid := auth.uid();
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED: Authentication session is required.' USING ERRCODE = '42501';
  END IF;

  -- 2. Verify Caller Has Worker Role
  SELECT role INTO v_worker_role
  FROM public.user_roles
  WHERE user_id = v_uid AND role = 'worker';

  IF v_worker_role IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN: User does not have worker role.' USING ERRCODE = '42501';
  END IF;

  -- 3. Validate Mandatory Full Name
  v_clean_name := BTRIM(p_full_name);
  IF v_clean_name IS NULL OR LENGTH(v_clean_name) < 2 THEN
    RAISE EXCEPTION 'INVALID_NAME: Full name must be at least 2 characters.' USING ERRCODE = '22023';
  END IF;

  -- 4. Validate Locality
  v_clean_locality := BTRIM(p_locality);
  IF v_clean_locality IS NULL OR LENGTH(v_clean_locality) < 2 THEN
    RAISE EXCEPTION 'INVALID_LOCALITY: Locality must be at least 2 characters.' USING ERRCODE = '22023';
  END IF;

  -- 5. Validate PIN Code (Indian 6-digit PIN)
  v_clean_pincode := BTRIM(p_pincode);
  IF v_clean_pincode IS NULL OR NOT (v_clean_pincode ~ '^[1-9][0-9]{5}$') THEN
    RAISE EXCEPTION 'INVALID_PINCODE: PIN code must be a valid 6-digit Indian PIN.' USING ERRCODE = '22023';
  END IF;

  -- 6. Validate Selfie Path
  IF p_selfie_path IS NULL OR LENGTH(BTRIM(p_selfie_path)) < 5 THEN
    RAISE EXCEPTION 'MISSING_SELFIE: A valid camera selfie must be uploaded.' USING ERRCODE = '22023';
  END IF;

  -- Security check: selfie path must belong to the user's directory
  IF NOT (p_selfie_path LIKE v_uid::TEXT || '/%') THEN
    RAISE EXCEPTION 'INVALID_STORAGE_PATH: Selfie path must reside in user folder.' USING ERRCODE = '42501';
  END IF;

  -- 7. Validate Skills Array
  IF NOT EXISTS (SELECT 1 FROM storage.objects WHERE bucket_id = 'worker-selfies' AND name = p_selfie_path
    AND metadata->>'mimetype' IN ('image/jpeg','image/png','image/webp') AND (metadata->>'size')::bigint BETWEEN 1 AND 2097152) THEN
    RAISE EXCEPTION 'Selfie upload missing' USING ERRCODE = '22023';
  END IF;
  IF coalesce(cardinality(p_skill_ids), 0) NOT BETWEEN 1 AND 5 OR
     (SELECT count(*) FROM public.skills WHERE id = ANY(p_skill_ids) AND is_active) <> cardinality(p_skill_ids) THEN
    RAISE EXCEPTION 'MISSING_SKILLS: Select one to five distinct active skills.' USING ERRCODE = '22023';
  END IF;

  -- 8. Update Core Profile Full Name
  UPDATE public.profiles
  SET full_name = v_clean_name,
      updated_at = NOW()
  WHERE id = v_uid;

  -- 9. Upsert Worker Profile with AUTOMATIC APPROVAL (status = 'active')
  INSERT INTO public.worker_profiles (
    user_id,
    locality,
    city,
    district,
    pincode,
    latitude,
    longitude,
    selfie_storage_path,
    is_selfie_verified,
    status,
    updated_at
  )
  VALUES (
    v_uid,
    v_clean_locality,
    'Ghazipur',
    'Ghazipur',
    v_clean_pincode,
    p_latitude,
    p_longitude,
    p_selfie_path,
    FALSE,
    'active', -- Automatic Worker Activation!
    NOW()
  )
  ON CONFLICT (user_id) DO UPDATE SET
    locality = EXCLUDED.locality,
    city = EXCLUDED.city,
    district = EXCLUDED.district,
    pincode = EXCLUDED.pincode,
    latitude = EXCLUDED.latitude,
    longitude = EXCLUDED.longitude,
    selfie_storage_path = EXCLUDED.selfie_storage_path,
    is_selfie_verified = public.worker_profiles.is_selfie_verified AND
      public.worker_profiles.selfie_storage_path = EXCLUDED.selfie_storage_path,
    review_status = CASE WHEN public.worker_profiles.selfie_storage_path = EXCLUDED.selfie_storage_path
      THEN public.worker_profiles.review_status ELSE 'not_reviewed' END,
    status = CASE 
      WHEN public.worker_profiles.status = 'suspended' THEN public.worker_profiles.status -- retain suspension if already suspended
      ELSE 'active'
    END,
    updated_at = NOW()
  RETURNING id, is_selfie_verified, status INTO v_worker_profile_id, v_verified, v_status;

  -- 10. Update Worker Skills (Delete old skills, insert selected skills)
  DELETE FROM public.worker_skills
  WHERE worker_profile_id = v_worker_profile_id;

  FOREACH v_skill_id IN ARRAY p_skill_ids
  LOOP
    INSERT INTO public.worker_skills (
      worker_profile_id,
      skill_id,
      custom_skill_name,
      created_at
    )
    VALUES (
      v_worker_profile_id,
      v_skill_id,
      p_custom_skill,
      NOW()
    )
    ON CONFLICT (worker_profile_id, skill_id) DO NOTHING;
  END LOOP;

  -- 11. Return Confirmed Worker Activation Payload
  RETURN jsonb_build_object(
    'success', TRUE,
    'worker_profile_id', v_worker_profile_id,
    'user_id', v_uid,
    'full_name', v_clean_name,
    'locality', v_clean_locality,
    'city', 'Ghazipur',
    'pincode', v_clean_pincode,
    'selfie_storage_path', p_selfie_path,
    'status', v_status,
    'is_selfie_verified', v_verified,
    'activated_at', NOW()
  );
END;
$$;
DROP FUNCTION public.admin_review_worker(uuid,text,text);
CREATE FUNCTION public.admin_review_worker(
  p_worker_id UUID,
  p_review_status TEXT, -- 'reviewed', 'needs_attention'
  p_expected_path TEXT,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  IF p_review_status NOT IN ('reviewed', 'needs_attention') THEN
    RAISE EXCEPTION 'Invalid review status. Must be reviewed or needs_attention.';
  END IF;

  UPDATE public.worker_profiles
  SET
    is_selfie_verified = (p_review_status = 'reviewed' AND EXISTS (
      SELECT 1 FROM storage.objects WHERE bucket_id = 'worker-selfies' AND name = worker_profiles.selfie_storage_path
    )),
    review_status = p_review_status::public.worker_review_status,
    review_notes = COALESCE(p_notes, review_notes),
    reviewed_at = NOW(),
    reviewed_by = v_admin_id,
    updated_at = NOW()
  WHERE id = p_worker_id AND selfie_storage_path IS NOT DISTINCT FROM p_expected_path
    AND (p_review_status <> 'reviewed' OR EXISTS (
      SELECT 1 FROM storage.objects WHERE bucket_id = 'worker-selfies' AND name = p_expected_path
    ));
  IF NOT FOUND THEN RAISE EXCEPTION 'Reload the worker evidence before review'; END IF;
  INSERT INTO public.admin_audit_logs(admin_id,action_type,entity_type,entity_id,details)
  VALUES(v_admin_id,'review_worker_profile','worker_profiles',p_worker_id,
    jsonb_build_object('review_status',p_review_status,'selfie_path',p_expected_path,'notes',p_notes));
  RETURN jsonb_build_object('success', TRUE, 'message', 'कार्यकर्ता समीक्षा स्थिति अद्यतन की गई।');
END;
$$;
CREATE OR REPLACE FUNCTION public.get_user_notifications(
  p_unread_only BOOLEAN DEFAULT FALSE,
  p_limit INT DEFAULT 20,
  p_offset INT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_items JSONB;
  v_unread_count INT;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT COUNT(*) INTO v_unread_count
  FROM public.notifications
  WHERE user_id = v_user_id AND is_read = FALSE;

  SELECT COALESCE(jsonb_agg(to_jsonb(t)), '[]'::jsonb) INTO v_items
  FROM (
    SELECT
      id,
      event_type,
      title,
      body,
      data,
      entity_type,
      entity_id,
      is_read,
      read_at,
      created_at
    FROM public.notifications
    WHERE user_id = v_user_id
      AND (NOT p_unread_only OR is_read = FALSE)
    ORDER BY created_at DESC
    LIMIT least(greatest(coalesce(p_limit,20),1),100) OFFSET greatest(coalesce(p_offset,0),0)
  ) t;

  RETURN jsonb_build_object(
    'notifications', v_items,
    'unread_count', v_unread_count
  );
END;
$$;

CREATE TABLE public.scheduler_runs (
  job text PRIMARY KEY CHECK (job IN ('dispatch-notifications','schedule-shift-reminders')),
  started_at timestamptz NOT NULL
);
ALTER TABLE public.scheduler_runs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.scheduler_runs FROM PUBLIC, anon, authenticated;
CREATE FUNCTION public.begin_scheduler_run(p_job text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
  INSERT INTO public.scheduler_runs VALUES (p_job, clock_timestamp())
  ON CONFLICT (job) DO UPDATE SET started_at = EXCLUDED.started_at
  WHERE scheduler_runs.started_at <= EXCLUDED.started_at - interval '10 seconds';
  RETURN FOUND;
END;
$$;
REVOKE ALL ON FUNCTION public.begin_scheduler_run(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.begin_scheduler_run(text) TO service_role;
REVOKE ALL ON FUNCTION public.claim_pending_outbox_batch(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_pending_outbox_batch(integer) TO service_role;
REVOKE ALL ON FUNCTION public.record_outbox_result(uuid,public.outbox_delivery_status,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_outbox_result(uuid,public.outbox_delivery_status,text,jsonb) TO service_role;
REVOKE ALL ON FUNCTION public.schedule_shift_reminders() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.schedule_shift_reminders() TO service_role;

REVOKE ALL ON FUNCTION public.admin_review_worker(uuid,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_worker(uuid,text,text,text) TO authenticated;
DROP POLICY IF EXISTS worker_selfies_select_own ON storage.objects;
CREATE POLICY worker_selfies_select_own ON storage.objects FOR SELECT TO authenticated USING (
  bucket_id = 'worker-selfies' AND ((storage.foldername(name))[1] = auth.uid()::text OR public.is_admin_user())
);
DROP POLICY IF EXISTS business_docs_insert ON public.business_verification_documents;
CREATE POLICY business_docs_insert ON public.business_verification_documents FOR INSERT TO authenticated WITH CHECK (
  uploaded_by = auth.uid() AND split_part(storage_path,'/',1) = business_id::text
  AND document_type IN ('business_registration','gst_certificate','visiting_card','business_photo','other')
  AND mime_type IN ('image/jpeg','image/png','image/webp','application/pdf') AND file_size_bytes BETWEEN 1 AND 10485760
  AND EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = business_verification_documents.business_id AND bm.user_id = auth.uid())
  AND EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id = 'business-documents' AND o.name = storage_path
    AND o.metadata->>'mimetype' = mime_type AND (o.metadata->>'size')::bigint = file_size_bytes)
);

-- Legacy onboarding issued these flags before any trusted review was recorded.
-- Existing worker account access is independent of this evidence flag.
UPDATE public.worker_profiles SET is_selfie_verified = false, review_status = 'not_reviewed'
WHERE is_selfie_verified AND NOT EXISTS (
  SELECT 1 FROM public.admin_audit_logs log WHERE log.entity_id = worker_profiles.id
    AND log.action_type = 'review_worker_profile' AND log.details->>'review_status' = 'reviewed'
    AND log.details->>'selfie_path' = worker_profiles.selfie_storage_path
);
DO $bound_lists$
DECLARE f record;
BEGIN
  FOR f IN SELECT p.oid, pg_get_functiondef(p.oid) AS definition FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace AND p.proname IN ('get_available_jobs_for_worker','get_owner_jobs')
  LOOP
    EXECUTE replace(replace(f.definition, 'LIMIT p_limit','LIMIT least(greatest(coalesce(p_limit,20),1),100)'),
      'OFFSET p_offset','OFFSET greatest(coalesce(p_offset,0),0)');
  END LOOP;
END;
$bound_lists$;
