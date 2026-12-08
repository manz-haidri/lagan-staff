-- ==============================================================================
-- LAGANSTAFF MIGRATION: Fix admin_audit_logs column mismatches & worker status RPCs
-- Migration: 20261201000002_fix_admin_audit_logs_rpcs.sql
-- Fixes:
--   1. public.admin_audit_logs uses columns (admin_id, action_type, entity_type,
--      entity_id, details) rather than (action, old_state, new_state, notes).
--      Updates all RPCs from Phases 5-8 to insert into the canonical columns.
--   2. admin_review_first_job uses public.is_admin_user() consistently.
--   3. admin_suspend_worker / admin_reactivate_worker use worker_profiles.status
--      instead of non-existent worker_profiles.account_status.
-- ==============================================================================

BEGIN;

-- 1. admin_review_first_job (Phase 5)
CREATE OR REPLACE FUNCTION public.admin_review_first_job(
  p_job_id UUID,
  p_action TEXT, -- 'approve' or 'reject'
  p_rejection_reason TEXT DEFAULT NULL,
  p_internal_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
  v_job RECORD;
  v_biz RECORD;
BEGIN
  IF v_admin_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Only platform administrators can review jobs.';
  END IF;

  -- Lock job and business rows FOR UPDATE
  SELECT * INTO v_job
  FROM public.jobs
  WHERE id = p_job_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Job not found.';
  END IF;

  SELECT * INTO v_biz
  FROM public.businesses
  WHERE id = v_job.business_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Associated business not found.';
  END IF;

  -- Admin cannot approve jobs belonging to unverified or suspended businesses
  IF v_biz.verification_status != 'verified' THEN
    RAISE EXCEPTION 'Cannot approve job: Business is not in verified state (current: %).', v_biz.verification_status;
  END IF;

  IF p_action = 'approve' THEN
    -- 1. Update Job to published
    UPDATE public.jobs
    SET
      status = 'published',
      approved_by = v_admin_id,
      approved_at = NOW(),
      published_at = NOW(),
      admin_rejection_reason = NULL,
      updated_at = NOW()
    WHERE id = p_job_id;

    -- 2. Mark Business as first job approved
    UPDATE public.businesses
    SET
      is_first_job_approved = TRUE,
      first_job_approved_at = NOW(),
      updated_at = NOW()
    WHERE id = v_biz.id;

    -- 3. Audit log
    INSERT INTO public.admin_audit_logs (
      admin_id,
      action_type,
      entity_type,
      entity_id,
      details
    ) VALUES (
      v_admin_id,
      'approve_first_job',
      'jobs',
      p_job_id,
      jsonb_build_object(
        'old_state', jsonb_build_object('status', v_job.status, 'is_first_job_approved', v_biz.is_first_job_approved),
        'new_state', jsonb_build_object('status', 'published', 'is_first_job_approved', TRUE, 'approved_at', NOW()),
        'notes', p_internal_notes
      )
    );

    RETURN jsonb_build_object(
      'success', TRUE,
      'job_id', p_job_id,
      'status', 'published',
      'is_first_job_approved', TRUE,
      'message', 'Job approved and business auto-publishing unlocked.'
    );

  ELSIF p_action = 'reject' THEN
    IF length(trim(COALESCE(p_rejection_reason, ''))) < 5 THEN
      RAISE EXCEPTION 'Rejection requires a detailed reason (at least 5 characters).';
    END IF;

    UPDATE public.jobs
    SET
      status = 'rejected',
      admin_rejection_reason = trim(p_rejection_reason),
      updated_at = NOW()
    WHERE id = p_job_id;

    -- Audit log
    INSERT INTO public.admin_audit_logs (
      admin_id,
      action_type,
      entity_type,
      entity_id,
      details
    ) VALUES (
      v_admin_id,
      'reject_first_job',
      'jobs',
      p_job_id,
      jsonb_build_object(
        'old_state', jsonb_build_object('status', v_job.status),
        'new_state', jsonb_build_object('status', 'rejected', 'reason', p_rejection_reason),
        'notes', p_internal_notes
      )
    );

    RETURN jsonb_build_object(
      'success', TRUE,
      'job_id', p_job_id,
      'status', 'rejected',
      'message', 'Job rejected with reason recorded.'
    );
  ELSE
    RAISE EXCEPTION 'Invalid review action: % (must be approve or reject).', p_action;
  END IF;
END;
$$;

-- 2. update_published_job (Phase 6)
CREATE OR REPLACE FUNCTION public.update_published_job(
  p_job_id UUID,
  p_description TEXT DEFAULT NULL,
  p_venue_name TEXT DEFAULT NULL,
  p_reporting_address TEXT DEFAULT NULL,
  p_locality TEXT DEFAULT NULL,
  p_payment_instructions TEXT DEFAULT NULL,
  p_food_provided BOOLEAN DEFAULT NULL,
  p_food_details TEXT DEFAULT NULL,
  p_transport_provided BOOLEAN DEFAULT NULL,
  p_transport_details TEXT DEFAULT NULL,
  p_special_instructions TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_job RECORD;
  v_old_state JSONB;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- Lock job and verify business ownership
  SELECT j.*, b.created_by AS biz_owner_id
  INTO v_job
  FROM public.jobs j
  JOIN public.businesses b ON b.id = j.business_id
  WHERE j.id = p_job_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Job not found.';
  END IF;

  IF v_job.biz_owner_id != v_user_id AND NOT EXISTS (
    SELECT 1 FROM public.business_members bm
    WHERE bm.business_id = v_job.business_id AND bm.user_id = v_user_id
  ) AND NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Not authorized to update this job.';
  END IF;

  IF v_job.status != 'published' THEN
    RAISE EXCEPTION 'This function is only for updating published jobs. Use save_job_draft or submit_job for drafts/rejected jobs.';
  END IF;

  v_old_state := jsonb_build_object(
    'description', v_job.description,
    'venue_name', v_job.venue_name,
    'reporting_address', v_job.reporting_address,
    'locality', v_job.locality,
    'special_instructions', v_job.special_instructions
  );

  UPDATE public.jobs
  SET
    description = COALESCE(p_description, description),
    venue_name = COALESCE(p_venue_name, venue_name),
    reporting_address = COALESCE(p_reporting_address, reporting_address),
    locality = COALESCE(p_locality, locality),
    payment_instructions = COALESCE(p_payment_instructions, payment_instructions),
    food_provided = COALESCE(p_food_provided, food_provided),
    food_details = COALESCE(p_food_details, food_details),
    transport_provided = COALESCE(p_transport_provided, transport_provided),
    transport_details = COALESCE(p_transport_details, transport_details),
    special_instructions = COALESCE(p_special_instructions, special_instructions),
    updated_at = NOW()
  WHERE id = p_job_id;

  -- Insert audit log for published job material change
  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_user_id,
    'update_published_job',
    'jobs',
    p_job_id,
    jsonb_build_object(
      'old_state', v_old_state,
      'new_state', jsonb_build_object('updated_at', NOW()),
      'notes', 'Owner updated non-critical shift details on published job.'
    )
  );

  RETURN jsonb_build_object(
    'success', TRUE,
    'job_id', p_job_id,
    'message', 'प्रकाशित कार्य का विवरण सफलतापूर्वक अपडेट कर दिया गया।'
  );
END;
$$;

-- 3. worker_check_in (Phase 7)
CREATE OR REPLACE FUNCTION public.worker_check_in(
  p_booking_id UUID,
  p_latitude DOUBLE PRECISION DEFAULT NULL,
  p_longitude DOUBLE PRECISION DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_worker_profile_id UUID;
  v_booking RECORD;
  v_job RECORD;
  v_now TIMESTAMPTZ := NOW();
  v_shift_start TIMESTAMPTZ;
  v_shift_date_str TEXT;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT id INTO v_worker_profile_id
  FROM public.worker_profiles
  WHERE user_id = v_user_id;

  IF v_worker_profile_id IS NULL THEN
    RAISE EXCEPTION 'Worker profile not found.';
  END IF;

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.';
  END IF;

  IF v_booking.worker_profile_id != v_worker_profile_id THEN
    RAISE EXCEPTION 'Unauthorized: Booking belongs to a different worker.';
  END IF;

  IF v_booking.status != 'confirmed' THEN
    IF v_booking.status = 'checked_in' THEN
      RETURN jsonb_build_object('success', TRUE, 'message', 'आप पहले ही चेक-इन कर चुके हैं।');
    END IF;
    RAISE EXCEPTION 'Booking is not in confirmed status (current: %).', v_booking.status;
  END IF;

  -- Load Job and validate Check-In Window (Asia/Kolkata)
  SELECT * INTO v_job FROM public.jobs WHERE id = v_booking.job_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Associated job not found.';
  END IF;

  -- Shift window: Allowed from 2 hours before start up to 4 hours after start time
  v_shift_date_str := v_job.shift_date::TEXT || ' ' || v_job.start_time::TEXT;
  v_shift_start := (v_shift_date_str || '+05:30')::TIMESTAMPTZ;

  IF v_now < (v_shift_start - INTERVAL '2 hours') THEN
    RAISE EXCEPTION 'चेक-इन विंडो अभी खुली नहीं है। आप शिफ्ट शुरू होने से 2 घंटे पहले चेक-इन कर सकते हैं।';
  END IF;

  IF v_now > (v_shift_start + INTERVAL '4 hours') THEN
    RAISE EXCEPTION 'चेक-इन विंडो समाप्त हो चुकी है। कृपया स्थल व्यवस्थापक (Owner) से संपर्क करें।';
  END IF;

  -- Update attendance_records
  UPDATE public.attendance_records
  SET
    attendance_status = 'checked_in',
    check_in_at = v_now,
    check_in_latitude = p_latitude,
    check_in_longitude = p_longitude,
    updated_at = v_now
  WHERE booking_id = p_booking_id;

  -- Update booking status
  UPDATE public.bookings
  SET
    status = 'checked_in',
    updated_at = v_now
  WHERE id = p_booking_id;

  -- Insert audit log
  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_user_id,
    'worker_check_in',
    'bookings',
    p_booking_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('status', 'confirmed'),
      'new_state', jsonb_build_object('status', 'checked_in', 'check_in_at', v_now),
      'notes', 'Worker self-checked in at venue.'
    )
  );

  RETURN jsonb_build_object(
    'success', TRUE,
    'booking_id', p_booking_id,
    'check_in_at', v_now,
    'message', 'चेक-इन सफलतापूर्वक दर्ज हुआ। आयोजक को आपकी उपस्थिति दिखाई दे रही है।'
  );
END;
$$;

-- 4. mark_worker_attendance (Phase 7)
CREATE OR REPLACE FUNCTION public.mark_worker_attendance(
  p_booking_id UUID,
  p_status TEXT, -- 'present', 'absent', 'no_show'
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_booking RECORD;
  v_att RECORD;
  v_now TIMESTAMPTZ := NOW();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF p_status NOT IN ('present', 'absent', 'no_show') THEN
    RAISE EXCEPTION 'Invalid attendance status. Must be present, absent, or no_show.';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.';
  END IF;

  -- Verify owner authority
  IF NOT EXISTS (
    SELECT 1 FROM public.businesses b
    WHERE b.id = v_booking.business_id AND (
      b.created_by = v_user_id OR
      EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = b.id AND bm.user_id = v_user_id)
    )
  ) AND NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Not authorized to mark attendance for this booking.';
  END IF;

  SELECT * INTO v_att FROM public.attendance_records WHERE booking_id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Attendance record not found for booking.';
  END IF;

  -- Update attendance record
  UPDATE public.attendance_records
  SET
    attendance_status = p_status::public.attendance_status,
    marked_by = v_user_id,
    marked_at = v_now,
    notes = COALESCE(p_notes, notes),
    updated_at = v_now
  WHERE booking_id = p_booking_id;

  -- If marked no_show, update booking status
  IF p_status = 'no_show' THEN
    UPDATE public.bookings
    SET status = 'no_show', updated_at = v_now
    WHERE id = p_booking_id;
  END IF;

  -- Audit log
  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_user_id,
    'mark_worker_attendance',
    'attendance_records',
    v_att.id,
    jsonb_build_object(
      'old_state', jsonb_build_object('attendance_status', v_att.attendance_status),
      'new_state', jsonb_build_object('attendance_status', p_status, 'marked_by', v_user_id),
      'notes', COALESCE(p_notes, 'Owner updated attendance status.')
    )
  );

  RETURN jsonb_build_object(
    'success', TRUE,
    'booking_id', p_booking_id,
    'attendance_status', p_status,
    'message', 'उपस्थिति सफलतापूर्वक दर्ज की गई।'
  );
END;
$$;

-- 5. complete_worker_work (Phase 7)
CREATE OR REPLACE FUNCTION public.complete_worker_work(
  p_booking_id UUID,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_booking RECORD;
  v_att RECORD;
  v_now TIMESTAMPTZ := NOW();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.';
  END IF;

  -- Verify owner authority
  IF NOT EXISTS (
    SELECT 1 FROM public.businesses b
    WHERE b.id = v_booking.business_id AND (
      b.created_by = v_user_id OR
      EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = b.id AND bm.user_id = v_user_id)
    )
  ) AND NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Not authorized to complete work for this booking.';
  END IF;

  SELECT * INTO v_att FROM public.attendance_records WHERE booking_id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Attendance record not found.';
  END IF;

  -- Only Present workers can be marked completed
  IF v_att.attendance_status != 'present' THEN
    RAISE EXCEPTION 'केवल उपस्थित (Present) कार्यकर्ताओं का कार्य संपन्न किया जा सकता है (वर्तमान स्थिति: %).', v_att.attendance_status;
  END IF;

  IF v_att.completion_status = 'completed' THEN
    RETURN jsonb_build_object('success', TRUE, 'message', 'कार्य पहले ही संपन्न चिह्नित हो चुका है।');
  END IF;

  -- Update attendance
  UPDATE public.attendance_records
  SET
    completion_status = 'completed',
    completed_at = v_now,
    notes = COALESCE(p_notes, notes),
    updated_at = v_now
  WHERE booking_id = p_booking_id;

  -- Update booking
  UPDATE public.bookings
  SET status = 'completed', updated_at = v_now
  WHERE id = p_booking_id;

  -- Audit log
  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_user_id,
    'complete_worker_work',
    'attendance_records',
    v_att.id,
    jsonb_build_object(
      'old_state', jsonb_build_object('completion_status', 'pending'),
      'new_state', jsonb_build_object('completion_status', 'completed', 'completed_at', v_now),
      'notes', COALESCE(p_notes, 'Owner confirmed work shift completion.')
    )
  );

  RETURN jsonb_build_object(
    'success', TRUE,
    'booking_id', p_booking_id,
    'completion_status', 'completed',
    'message', 'कार्य सफलतापूर्वक संपन्न चिह्नित किया गया।'
  );
END;
$$;

-- 6. cancel_worker_booking (Phase 7)
CREATE OR REPLACE FUNCTION public.cancel_worker_booking(
  p_booking_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_booking RECORD;
  v_worker_profile_id UUID;
  v_is_worker BOOLEAN := FALSE;
  v_is_owner BOOLEAN := FALSE;
  v_new_status public.booking_status;
  v_now TIMESTAMPTZ := NOW();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booking not found.';
  END IF;

  -- Cannot cancel completed shifts
  IF v_booking.status = 'completed' THEN
    RAISE EXCEPTION 'संपन्न हो चुके कार्य की बुकिंग रद्द नहीं की जा सकती।';
  END IF;

  -- Check if worker
  SELECT id INTO v_worker_profile_id FROM public.worker_profiles WHERE user_id = v_user_id;
  IF v_worker_profile_id IS NOT NULL AND v_booking.worker_profile_id = v_worker_profile_id THEN
    v_is_worker := TRUE;
    v_new_status := 'cancelled_by_worker';
  END IF;

  -- Check if owner or admin
  IF NOT v_is_worker THEN
    IF EXISTS (
      SELECT 1 FROM public.businesses b
      WHERE b.id = v_booking.business_id AND (
        b.created_by = v_user_id OR
        EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = b.id AND bm.user_id = v_user_id)
      )
    ) OR public.is_admin_user() THEN
      v_is_owner := TRUE;
      v_new_status := 'cancelled_by_owner';
    END IF;
  END IF;

  IF NOT v_is_worker AND NOT v_is_owner THEN
    RAISE EXCEPTION 'Not authorized to cancel this booking.';
  END IF;

  -- Update booking
  UPDATE public.bookings
  SET status = v_new_status, updated_at = v_now
  WHERE id = p_booking_id;

  -- Insert immutable cancellation record
  INSERT INTO public.booking_cancellation_records (
    booking_id,
    job_id,
    worker_profile_id,
    cancelled_by,
    cancellation_reason,
    cancelled_at,
    previous_status,
    new_status
  ) VALUES (
    p_booking_id,
    v_booking.job_id,
    v_booking.worker_profile_id,
    v_user_id,
    p_reason,
    v_now,
    v_booking.status,
    v_new_status
  );

  -- Decrement confirmed workers on job if greater than 0
  UPDATE public.jobs
  SET
    workers_confirmed = GREATEST(0, workers_confirmed - 1),
    updated_at = v_now
  WHERE id = v_booking.job_id;

  -- Audit log
  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_user_id,
    'cancel_worker_booking',
    'bookings',
    p_booking_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('status', v_booking.status),
      'new_state', jsonb_build_object('status', v_new_status, 'cancelled_by', v_user_id),
      'notes', COALESCE(p_reason, 'Booking cancelled.')
    )
  );

  RETURN jsonb_build_object(
    'success', TRUE,
    'booking_id', p_booking_id,
    'status', v_new_status,
    'message', 'बुकिंग सफलतापूर्वक रद्द कर दी गई।'
  );
END;
$$;

-- 7. admin_suspend_worker & admin_reactivate_worker (Phase 8 + worker_profiles.status fix)
CREATE OR REPLACE FUNCTION public.admin_suspend_worker(
  p_worker_id UUID,
  p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
  v_worker RECORD;
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  SELECT * INTO v_worker FROM public.worker_profiles WHERE id = p_worker_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Worker profile not found.';
  END IF;

  UPDATE public.worker_profiles
  SET
    status = 'suspended',
    review_status = 'needs_attention',
    review_notes = p_reason,
    reviewed_at = NOW(),
    reviewed_by = v_admin_id,
    updated_at = NOW()
  WHERE id = p_worker_id;

  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_admin_id,
    'suspend_worker',
    'worker_profiles',
    p_worker_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('status', v_worker.status),
      'new_state', jsonb_build_object('status', 'suspended'),
      'notes', p_reason
    )
  );

  RETURN jsonb_build_object('success', TRUE, 'message', 'कार्यकर्ता खाता निलंबित कर दिया गया।');
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reactivate_worker(
  p_worker_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
  v_worker RECORD;
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  SELECT * INTO v_worker FROM public.worker_profiles WHERE id = p_worker_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Worker profile not found.';
  END IF;

  UPDATE public.worker_profiles
  SET
    status = 'active',
    reviewed_at = NOW(),
    reviewed_by = v_admin_id,
    updated_at = NOW()
  WHERE id = p_worker_id;

  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_admin_id,
    'reactivate_worker',
    'worker_profiles',
    p_worker_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('status', v_worker.status),
      'new_state', jsonb_build_object('status', 'active'),
      'notes', 'Admin restored active status.'
    )
  );

  RETURN jsonb_build_object('success', TRUE, 'message', 'कार्यकर्ता खाता पुनः सक्रिय कर दिया गया।');
END;
$$;

-- 8. admin_review_worker (Phase 8 3-arg signature preserved for compatibility)
CREATE OR REPLACE FUNCTION public.admin_review_worker(
  p_worker_id UUID,
  p_review_status TEXT, -- 'reviewed', 'needs_attention'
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
    review_status = p_review_status::public.worker_review_status,
    review_notes = COALESCE(p_notes, review_notes),
    reviewed_at = NOW(),
    reviewed_by = v_admin_id,
    updated_at = NOW()
  WHERE id = p_worker_id;

  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_admin_id,
    'review_worker_profile',
    'worker_profiles',
    p_worker_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('review_status', 'not_reviewed'),
      'new_state', jsonb_build_object('review_status', p_review_status),
      'notes', p_notes
    )
  );

  RETURN jsonb_build_object('success', TRUE, 'message', 'कार्यकर्ता समीक्षा स्थिति अद्यतन की गई।');
END;
$$;

-- 9. admin_resolve_complaint (Phase 8)
CREATE OR REPLACE FUNCTION public.admin_resolve_complaint(
  p_complaint_id UUID,
  p_status TEXT, -- 'under_review', 'resolved', 'dismissed'
  p_admin_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
  v_comp RECORD;
  v_now TIMESTAMPTZ := NOW();
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  IF p_status NOT IN ('under_review', 'resolved', 'dismissed') THEN
    RAISE EXCEPTION 'Invalid status. Must be under_review, resolved, or dismissed.';
  END IF;

  SELECT * INTO v_comp FROM public.complaints WHERE id = p_complaint_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Complaint not found.';
  END IF;

  UPDATE public.complaints
  SET
    complaint_status = p_status::public.complaint_status,
    admin_notes = COALESCE(p_admin_notes, admin_notes),
    assigned_admin_id = v_admin_id,
    resolved_at = CASE WHEN p_status IN ('resolved', 'dismissed') THEN v_now ELSE NULL END,
    updated_at = v_now
  WHERE id = p_complaint_id;

  IF p_admin_notes IS NOT NULL AND trim(p_admin_notes) != '' THEN
    INSERT INTO public.complaint_notes (complaint_id, admin_id, note)
    VALUES (p_complaint_id, v_admin_id, p_admin_notes);
  END IF;

  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_admin_id,
    'resolve_complaint',
    'complaints',
    p_complaint_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('complaint_status', v_comp.complaint_status),
      'new_state', jsonb_build_object('complaint_status', p_status),
      'notes', p_admin_notes
    )
  );

  RETURN jsonb_build_object('success', TRUE, 'message', 'शिकायत स्थिति सफलतापूर्वक अपडेट की गई।');
END;
$$;

-- 10. admin_upsert_category & admin_toggle_category_status (Phase 8)
CREATE OR REPLACE FUNCTION public.admin_upsert_category(
  p_id UUID DEFAULT NULL,
  p_name VARCHAR DEFAULT NULL,
  p_slug VARCHAR DEFAULT NULL,
  p_description TEXT DEFAULT NULL,
  p_is_active BOOLEAN DEFAULT TRUE,
  p_display_order INT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
  v_cat_id UUID;
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  IF p_id IS NULL THEN
    -- Insert new category
    INSERT INTO public.categories (name, slug, description, is_active, display_order, created_at, updated_at)
    VALUES (p_name, p_slug, p_description, p_is_active, p_display_order, NOW(), NOW())
    RETURNING id INTO v_cat_id;

    INSERT INTO public.admin_audit_logs (
      admin_id,
      action_type,
      entity_type,
      entity_id,
      details
    ) VALUES (
      v_admin_id,
      'create_category',
      'categories',
      v_cat_id,
      jsonb_build_object(
        'new_state', jsonb_build_object('name', p_name, 'slug', p_slug),
        'notes', 'Admin added new category'
      )
    );
  ELSE
    -- Update existing category without breaking foreign keys
    UPDATE public.categories
    SET
      name = COALESCE(p_name, name),
      slug = COALESCE(p_slug, slug),
      description = COALESCE(p_description, description),
      is_active = COALESCE(p_is_active, is_active),
      display_order = COALESCE(p_display_order, display_order),
      updated_at = NOW()
    WHERE id = p_id;
    v_cat_id := p_id;

    INSERT INTO public.admin_audit_logs (
      admin_id,
      action_type,
      entity_type,
      entity_id,
      details
    ) VALUES (
      v_admin_id,
      'update_category',
      'categories',
      v_cat_id,
      jsonb_build_object(
        'new_state', jsonb_build_object('name', p_name, 'is_active', p_is_active),
        'notes', 'Admin updated category details'
      )
    );
  END IF;

  RETURN jsonb_build_object('success', TRUE, 'category_id', v_cat_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_toggle_category_status(
  p_category_id UUID,
  p_is_active BOOLEAN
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

  UPDATE public.categories
  SET is_active = p_is_active, updated_at = NOW()
  WHERE id = p_category_id;

  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_admin_id,
    'toggle_category_status',
    'categories',
    p_category_id,
    jsonb_build_object(
      'new_state', jsonb_build_object('is_active', p_is_active),
      'notes', 'Admin changed active status'
    )
  );

  RETURN jsonb_build_object('success', TRUE, 'is_active', p_is_active);
END;
$$;

-- 11. admin_cancel_job (Phase 8)
CREATE OR REPLACE FUNCTION public.admin_cancel_job(
  p_job_id UUID,
  p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id UUID := auth.uid();
  v_job RECORD;
  v_now TIMESTAMPTZ := NOW();
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  SELECT * INTO v_job FROM public.jobs WHERE id = p_job_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Job not found.';
  END IF;

  UPDATE public.jobs
  SET
    status = 'cancelled',
    cancelled_at = v_now,
    cancellation_reason = p_reason,
    updated_at = v_now
  WHERE id = p_job_id;

  INSERT INTO public.admin_audit_logs (
    admin_id,
    action_type,
    entity_type,
    entity_id,
    details
  ) VALUES (
    v_admin_id,
    'admin_cancel_job',
    'jobs',
    p_job_id,
    jsonb_build_object(
      'old_state', jsonb_build_object('status', v_job.status),
      'new_state', jsonb_build_object('status', 'cancelled'),
      'notes', p_reason
    )
  );

  RETURN jsonb_build_object('success', TRUE, 'message', 'कार्य प्रशासनिक रूप से रद्द कर दिया गया।');
END;
$$;

COMMIT;
