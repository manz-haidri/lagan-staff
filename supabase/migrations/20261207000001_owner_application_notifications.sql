-- Notify business owners when workers apply and expose worker phone/locality to authorized owners.

CREATE OR REPLACE FUNCTION public.submit_job_application(p_job_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  worker public.worker_profiles%ROWTYPE;
  job public.jobs%ROWTYPE;
  v_owner_user_id uuid;
  v_worker_name text;
  v_title text;
  v_body text;
  v_payload jsonb;
  v_event_key text;
BEGIN
  SELECT * INTO worker FROM public.worker_profiles WHERE user_id = auth.uid() FOR SHARE;
  IF NOT FOUND OR worker.status <> 'active' THEN
    RAISE EXCEPTION 'An active worker profile is required.';
  END IF;

  SELECT * INTO job FROM public.jobs WHERE id = p_job_id FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This job is unavailable.'; END IF;

  IF EXISTS (
    SELECT 1 FROM public.job_applications a
    WHERE a.job_id = job.id AND a.worker_profile_id = worker.id
  ) THEN
    RETURN;
  END IF;

  IF job.status <> 'published'
     OR job.shift_date < (now() AT TIME ZONE 'Asia/Kolkata')::date
     OR job.workers_confirmed >= job.workers_needed THEN
    RAISE EXCEPTION 'This job is no longer accepting applications.';
  END IF;

  INSERT INTO public.job_applications (job_id, worker_profile_id)
    VALUES (job.id, worker.id) ON CONFLICT DO NOTHING;

  SELECT b.created_by INTO v_owner_user_id
  FROM public.businesses b
  WHERE b.id = job.business_id;

  SELECT COALESCE(NULLIF(trim(p.full_name), ''), 'Worker') INTO v_worker_name
  FROM public.profiles p
  WHERE p.id = worker.user_id;

  IF v_owner_user_id IS NOT NULL THEN
    v_event_key := 'application_received:' || job.id || ':' || worker.id;
    v_title := 'नया आवेदन प्राप्त (New Applicant)';
    v_body := COALESCE(v_worker_name, 'Worker') || ' ने "' || job.title || '" के लिए आवेदन किया है।';
    v_payload := jsonb_build_object(
      'job_id', job.id,
      'worker_profile_id', worker.id,
      'event', 'application_received'
    );

    INSERT INTO public.notifications (
      user_id, event_type, title, body, data, entity_type, entity_id
    )
    VALUES (
      v_owner_user_id, 'application_received', v_title, v_body,
      v_payload, 'application', job.id
    );

    INSERT INTO public.notification_outbox (
      event_key, event_type, recipient_user_id, title, body, payload, notification_channel
    )
    VALUES (
      v_event_key, 'application_received', v_owner_user_id, v_title, v_body,
      v_payload, 'application_updates'
    )
    ON CONFLICT (event_key) DO NOTHING;
  END IF;
END;
$$;

DROP FUNCTION IF EXISTS public.get_job_applicants(uuid);
CREATE FUNCTION public.get_job_applicants(p_job_id uuid)
RETURNS TABLE (
  worker_profile_id uuid,
  worker_name text,
  booking_status text,
  worker_phone text,
  worker_locality text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    w.id,
    p.full_name::text,
    booking.status::text,
    p.phone::text,
    w.locality::text
  FROM public.job_applications a
  JOIN public.worker_profiles w ON w.id = a.worker_profile_id
  JOIN public.profiles p ON p.id = w.user_id
  JOIN public.jobs j ON j.id = a.job_id
  JOIN public.businesses b ON b.id = j.business_id
  LEFT JOIN public.bookings booking
    ON booking.job_id = j.id AND booking.worker_profile_id = w.id
  WHERE j.id = p_job_id AND (
    b.created_by = auth.uid() OR EXISTS (
      SELECT 1 FROM public.business_members m
      WHERE m.business_id = b.id AND m.user_id = auth.uid()
    )
  )
  ORDER BY a.applied_at, a.worker_profile_id;
$$;

REVOKE ALL ON FUNCTION public.get_job_applicants(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_job_applicants(uuid) TO authenticated;
