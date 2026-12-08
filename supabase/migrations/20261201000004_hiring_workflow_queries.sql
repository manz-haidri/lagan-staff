CREATE OR REPLACE FUNCTION public.get_available_jobs_for_worker(
  p_search_query TEXT DEFAULT NULL,
  p_category_id UUID DEFAULT NULL,
  p_city TEXT DEFAULT NULL,
  p_locality TEXT DEFAULT NULL,
  p_shift_date DATE DEFAULT NULL,
  p_start_date DATE DEFAULT NULL,
  p_end_date DATE DEFAULT NULL,
  p_shift_type TEXT DEFAULT NULL, -- 'morning', 'evening', 'night'
  p_min_wage NUMERIC DEFAULT NULL,
  p_max_wage NUMERIC DEFAULT NULL,
  p_food_provided BOOLEAN DEFAULT NULL,
  p_transport_provided BOOLEAN DEFAULT NULL,
  p_skill_ids UUID[] DEFAULT NULL,
  p_limit INT DEFAULT 20,
  p_offset INT DEFAULT 0
)
RETURNS TABLE (
  id UUID,
  business_id UUID,
  business_name TEXT,
  business_locality TEXT,
  business_category TEXT,
  business_verification_status TEXT,
  category_id UUID,
  category_name TEXT,
  title VARCHAR,
  description TEXT,
  venue_name VARCHAR,
  reporting_address TEXT,
  locality VARCHAR,
  city VARCHAR,
  district VARCHAR,
  shift_date DATE,
  start_time TIME,
  end_time TIME,
  is_overnight BOOLEAN,
  workers_needed INT,
  workers_confirmed INT,
  wage_amount NUMERIC,
  wage_rate_unit VARCHAR,
  payment_instructions TEXT,
  food_provided BOOLEAN,
  food_details TEXT,
  transport_provided BOOLEAN,
  transport_details TEXT,
  special_instructions TEXT,
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ,
  skills JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    j.id,
    j.business_id,
    b.name::text AS business_name,
    b.locality::text AS business_locality,
    b.business_type::TEXT AS business_category,
    b.verification_status::TEXT AS business_verification_status,
    j.category_id,
    c.name::text AS category_name,
    j.title,
    j.description,
    j.venue_name,
    j.reporting_address,
    j.locality,
    j.city,
    j.district,
    j.shift_date,
    j.start_time,
    j.end_time,
    j.is_overnight,
    j.workers_needed,
    j.workers_confirmed,
    j.wage_amount,
    j.wage_rate_unit,
    j.payment_instructions,
    j.food_provided,
    j.food_details,
    j.transport_provided,
    j.transport_details,
    j.special_instructions,
    j.published_at,
    j.created_at,
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', s.id,
            'name', s.name
          )
        )
        FROM public.job_skills js
        JOIN public.skills s ON s.id = js.skill_id
        WHERE js.job_id = j.id
      ),
      '[]'::jsonb
    ) AS skills
  FROM public.jobs j
  JOIN public.businesses b ON b.id = j.business_id
  JOIN public.categories c ON c.id = j.category_id
  WHERE j.status = 'published'
    AND b.verification_status = 'verified'
    -- MANDATORY EXPIRED FILTER: Only future or currently valid shifts are discoverable
    AND j.shift_date >= CURRENT_DATE
    -- Free text search
    AND (
      p_search_query IS NULL OR trim(p_search_query) = '' OR
      j.title ILIKE '%' || trim(p_search_query) || '%' OR
      b.name ILIKE '%' || trim(p_search_query) || '%' OR
      j.venue_name ILIKE '%' || trim(p_search_query) || '%' OR
      j.locality ILIKE '%' || trim(p_search_query) || '%'
    )
    -- Category
    AND (p_category_id IS NULL OR j.category_id = p_category_id)
    -- City & Locality
    AND (p_city IS NULL OR p_city = '' OR p_city = 'all' OR j.city ILIKE '%' || p_city || '%')
    AND (p_locality IS NULL OR p_locality = '' OR p_locality = 'all' OR j.locality ILIKE '%' || p_locality || '%')
    -- Date & Date Range
    AND (p_shift_date IS NULL OR j.shift_date = p_shift_date)
    AND (p_start_date IS NULL OR j.shift_date >= p_start_date)
    AND (p_end_date IS NULL OR j.shift_date <= p_end_date)
    -- Shift Timing Filter
    AND (
      p_shift_type IS NULL OR p_shift_type = '' OR p_shift_type = 'all' OR
      (p_shift_type = 'morning' AND j.start_time >= '05:00:00'::TIME AND j.start_time < '12:00:00'::TIME) OR
      (p_shift_type = 'evening' AND j.start_time >= '12:00:00'::TIME AND j.start_time < '18:00:00'::TIME) OR
      (p_shift_type = 'night' AND (j.start_time >= '18:00:00'::TIME OR j.is_overnight = TRUE))
    )
    -- Wage Bounds
    AND (p_min_wage IS NULL OR j.wage_amount >= p_min_wage)
    AND (p_max_wage IS NULL OR j.wage_amount <= p_max_wage)
    -- Perks
    AND (p_food_provided IS NULL OR j.food_provided = p_food_provided)
    AND (p_transport_provided IS NULL OR j.transport_provided = p_transport_provided)
    -- Skills relationship
    AND (
      p_skill_ids IS NULL OR array_length(p_skill_ids, 1) IS NULL OR
      EXISTS (
        SELECT 1 FROM public.job_skills js2
        WHERE js2.job_id = j.id AND js2.skill_id = ANY(p_skill_ids)
      )
    )
  ORDER BY j.shift_date ASC, j.start_time ASC, j.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_owner_jobs(
  p_business_id UUID,
  p_status_filter TEXT DEFAULT NULL,
  p_search_query TEXT DEFAULT NULL,
  p_limit INT DEFAULT 40,
  p_offset INT DEFAULT 0
)
RETURNS TABLE (
  id UUID,
  business_id UUID,
  category_id UUID,
  category_name TEXT,
  title VARCHAR,
  description TEXT,
  venue_name VARCHAR,
  reporting_address TEXT,
  locality VARCHAR,
  city VARCHAR,
  shift_date DATE,
  start_time TIME,
  end_time TIME,
  is_overnight BOOLEAN,
  workers_needed INT,
  workers_confirmed INT,
  wage_amount NUMERIC,
  wage_rate_unit VARCHAR,
  food_provided BOOLEAN,
  transport_provided BOOLEAN,
  special_instructions TEXT,
  is_first_job BOOLEAN,
  status public.job_status,
  admin_rejection_reason TEXT,
  created_at TIMESTAMPTZ,
  published_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ,
  skills JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- Validate ownership
  IF NOT EXISTS (
    SELECT 1 FROM public.businesses b
    WHERE b.id = p_business_id AND (
      b.created_by = v_user_id OR
      EXISTS (
        SELECT 1 FROM public.business_members bm
        WHERE bm.business_id = p_business_id AND bm.user_id = v_user_id
      )
    )
  ) AND NOT EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = v_user_id AND ur.role = 'admin'
  ) THEN
    RAISE EXCEPTION 'Not authorized to view jobs for this business.';
  END IF;

  RETURN QUERY
  SELECT
    j.id,
    j.business_id,
    j.category_id,
    c.name::text AS category_name,
    j.title,
    j.description,
    j.venue_name,
    j.reporting_address,
    j.locality,
    j.city,
    j.shift_date,
    j.start_time,
    j.end_time,
    j.is_overnight,
    j.workers_needed,
    j.workers_confirmed,
    j.wage_amount,
    j.wage_rate_unit,
    j.food_provided,
    j.transport_provided,
    j.special_instructions,
    j.is_first_job,
    j.status,
    j.admin_rejection_reason,
    j.created_at,
    j.published_at,
    j.updated_at,
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', s.id,
            'name', s.name
          )
        )
        FROM public.job_skills js
        JOIN public.skills s ON s.id = js.skill_id
        WHERE js.job_id = j.id
      ),
      '[]'::jsonb
    ) AS skills
  FROM public.jobs j
  JOIN public.categories c ON c.id = j.category_id
  WHERE j.business_id = p_business_id
    AND (
      p_status_filter IS NULL OR p_status_filter = 'all' OR
      (p_status_filter = 'expired' AND j.status = 'published' AND j.shift_date < CURRENT_DATE) OR
      (p_status_filter != 'expired' AND j.status::TEXT = p_status_filter)
    )
    AND (
      p_search_query IS NULL OR trim(p_search_query) = '' OR
      j.title ILIKE '%' || trim(p_search_query) || '%' OR
      j.venue_name ILIKE '%' || trim(p_search_query) || '%' OR
      j.locality ILIKE '%' || trim(p_search_query) || '%'
    )
  ORDER BY j.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_owner_job_attendance_roster(
  p_job_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_job RECORD;
  v_roster JSONB;
  v_total_confirmed INT := 0;
  v_checked_in INT := 0;
  v_present INT := 0;
  v_absent INT := 0;
  v_no_show INT := 0;
  v_completed INT := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT j.*, b.created_by as biz_owner_id
  INTO v_job
  FROM public.jobs j
  JOIN public.businesses b ON b.id = j.business_id
  WHERE j.id = p_job_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Job not found.';
  END IF;

  IF v_job.biz_owner_id != v_user_id AND NOT EXISTS (
    SELECT 1 FROM public.business_members bm
    WHERE bm.business_id = v_job.business_id AND bm.user_id = v_user_id
  ) AND NOT EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = v_user_id AND ur.role = 'admin'
  ) THEN
    RAISE EXCEPTION 'Not authorized to view roster for this job.';
  END IF;

  -- Build workers list
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'booking_id', b.id,
        'worker_profile_id', wp.id,
        'full_name', p.full_name,
        'mobile_number', p.phone,
        'selfie_url', wp.selfie_storage_path,
        'agreed_wage', b.agreed_wage,
        'booking_status', b.status,
        'checkin_code', b.checkin_code,
        'attendance_status', COALESCE(ar.attendance_status, 'pending'),
        'check_in_at', ar.check_in_at,
        'marked_at', ar.marked_at,
        'completion_status', COALESCE(ar.completion_status, 'pending'),
        'completed_at', ar.completed_at,
        'notes', ar.notes,
        'skills', COALESCE(
          (
            SELECT jsonb_agg(s.name)
            FROM public.worker_skills ws
            JOIN public.skills s ON s.id = ws.skill_id
            WHERE ws.worker_profile_id = wp.id
          ),
          '[]'::jsonb
        )
      ) ORDER BY ar.check_in_at ASC NULLS LAST, b.confirmed_at ASC
    ),
    '[]'::jsonb
  ) INTO v_roster
  FROM public.bookings b
  JOIN public.worker_profiles wp ON wp.id = b.worker_profile_id
  JOIN public.profiles p ON p.id = wp.user_id
  LEFT JOIN public.attendance_records ar ON ar.booking_id = b.id
  WHERE b.job_id = p_job_id
    AND b.status NOT IN ('cancelled_by_worker', 'cancelled_by_owner');

  -- Calculate summary metrics
  SELECT
    COUNT(*),
    COUNT(*) FILTER (WHERE ar.attendance_status = 'checked_in'),
    COUNT(*) FILTER (WHERE ar.attendance_status = 'present'),
    COUNT(*) FILTER (WHERE ar.attendance_status = 'absent'),
    COUNT(*) FILTER (WHERE ar.attendance_status = 'no_show' OR b.status = 'no_show'),
    COUNT(*) FILTER (WHERE ar.completion_status = 'completed')
  INTO
    v_total_confirmed,
    v_checked_in,
    v_present,
    v_absent,
    v_no_show,
    v_completed
  FROM public.bookings b
  LEFT JOIN public.attendance_records ar ON ar.booking_id = b.id
  WHERE b.job_id = p_job_id
    AND b.status NOT IN ('cancelled_by_worker', 'cancelled_by_owner');

  RETURN jsonb_build_object(
    'job_id', p_job_id,
    'job_title', v_job.title,
    'shift_date', v_job.shift_date,
    'start_time', v_job.start_time,
    'end_time', v_job.end_time,
    'workers_needed', v_job.workers_needed,
    'metrics', jsonb_build_object(
      'total_confirmed', v_total_confirmed,
      'checked_in', v_checked_in,
      'present', v_present,
      'absent', v_absent,
      'no_show', v_no_show,
      'completed', v_completed
    ),
    'roster', v_roster
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_worker_bookings(
  p_filter TEXT DEFAULT 'upcoming', -- 'upcoming', 'history', 'all'
  p_limit INT DEFAULT 30,
  p_offset INT DEFAULT 0
)
RETURNS TABLE (
  booking_id UUID,
  job_id UUID,
  business_name TEXT,
  category_name TEXT,
  job_title VARCHAR,
  venue_name VARCHAR,
  reporting_address TEXT,
  locality VARCHAR,
  city VARCHAR,
  shift_date DATE,
  start_time TIME,
  end_time TIME,
  is_overnight BOOLEAN,
  agreed_wage NUMERIC,
  booking_status public.booking_status,
  checkin_code VARCHAR,
  attendance_status public.attendance_status,
  check_in_at TIMESTAMPTZ,
  completion_status public.work_completion_status,
  completed_at TIMESTAMPTZ,
  special_instructions TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_worker_profile_id UUID;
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

  RETURN QUERY
  SELECT
    b.id AS booking_id,
    j.id AS job_id,
    biz.name::text AS business_name,
    c.name::text AS category_name,
    j.title AS job_title,
    j.venue_name,
    j.reporting_address,
    j.locality,
    j.city,
    j.shift_date,
    j.start_time,
    j.end_time,
    j.is_overnight,
    b.agreed_wage,
    b.status AS booking_status,
    b.checkin_code,
    COALESCE(ar.attendance_status, 'pending') AS attendance_status,
    ar.check_in_at,
    COALESCE(ar.completion_status, 'pending') AS completion_status,
    ar.completed_at,
    j.special_instructions
  FROM public.bookings b
  JOIN public.jobs j ON j.id = b.job_id
  JOIN public.businesses biz ON biz.id = b.business_id
  JOIN public.categories c ON c.id = j.category_id
  LEFT JOIN public.attendance_records ar ON ar.booking_id = b.id
  WHERE b.worker_profile_id = v_worker_profile_id
    AND (
      p_filter = 'all' OR
      (p_filter = 'upcoming' AND j.shift_date >= CURRENT_DATE AND b.status IN ('confirmed', 'checked_in')) OR
      (p_filter = 'history' AND (j.shift_date < CURRENT_DATE OR b.status IN ('completed', 'cancelled_by_worker', 'cancelled_by_owner', 'no_show')))
    )
  ORDER BY j.shift_date DESC, j.start_time DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_on_job_cancelled()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking RECORD;
  v_owner_user_id UUID;
  v_title TEXT;
  v_body TEXT;
  v_event_key TEXT;
  v_payload JSONB;
BEGIN
  IF NEW.status = 'cancelled' AND OLD.status <> 'cancelled' THEN
    v_title := 'कार्य निरस्त (Job Cancelled)';
    v_body := '"' || NEW.title || '" कार्य निरस्त कर दिया गया है। कृपया अपने बुकिंग विवरण की जाँच करें।';

    v_payload := jsonb_build_object(
      'job_id', NEW.id,
      'title', NEW.title,
      'shift_date', NEW.shift_date,
      'entity_type', 'job',
      'entity_id', NEW.id
    );

    -- 1. Notify affected confirmed Workers
    FOR v_booking IN
      SELECT b.id AS booking_id, wp.user_id
      FROM public.bookings b
      JOIN public.worker_profiles wp ON wp.id = b.worker_profile_id
      WHERE b.job_id = NEW.id AND b.status IN ('confirmed', 'checked_in')
    LOOP
      v_event_key := 'job_cancelled:' || NEW.id || ':' || v_booking.user_id;

      INSERT INTO public.notifications (
        user_id, event_type, title, body, data, entity_type, entity_id
      )
      VALUES (
        v_booking.user_id, 'job_cancelled', v_title, v_body, v_payload, 'booking', v_booking.booking_id
      );

      INSERT INTO public.notification_outbox (
        event_key, event_type, recipient_user_id, title, body, payload, notification_channel
      )
      VALUES (
        v_event_key, 'job_cancelled', v_booking.user_id, v_title, v_body, v_payload, 'booking_updates'
      )
      ON CONFLICT (event_key) DO NOTHING;
    END LOOP;

    -- 2. Notify Job Owner if cancelled by an Administrator
    IF NEW.cancelled_by IS NOT NULL THEN
      SELECT b.created_by INTO v_owner_user_id
      FROM public.businesses b
      WHERE b.id = NEW.business_id;

      IF v_owner_user_id IS NOT NULL AND v_owner_user_id <> NEW.cancelled_by THEN
        v_event_key := 'job_cancelled_owner:' || NEW.id || ':' || v_owner_user_id;

        INSERT INTO public.notifications (
          user_id, event_type, title, body, data, entity_type, entity_id
        )
        VALUES (
          v_owner_user_id, 'job_cancelled', 'कार्य निरस्त हुआ (Admin Notice)',
          'व्यवस्थापक द्वारा "' || NEW.title || '" कार्य निरस्त किया गया है।',
          v_payload, 'job', NEW.id
        );

        INSERT INTO public.notification_outbox (
          event_key, event_type, recipient_user_id, title, body, payload, notification_channel
        )
        VALUES (
          v_event_key, 'job_cancelled', v_owner_user_id, 'कार्य निरस्त हुआ (Admin Notice)',
          'व्यवस्थापक द्वारा "' || NEW.title || '" कार्य निरस्त किया गया है।',
          v_payload, 'booking_updates'
        )
        ON CONFLICT (event_key) DO NOTHING;
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_on_booking_confirmed()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_job RECORD;
  v_worker_user_id UUID;
  v_owner_user_id UUID;
  v_event_key TEXT;
  v_payload JSONB;
BEGIN
  IF NEW.status = 'confirmed' AND (OLD IS NULL OR OLD.status <> 'confirmed') THEN
    SELECT * INTO v_job FROM public.jobs WHERE id = NEW.job_id;

    -- Get Worker user_id
    SELECT wp.user_id INTO v_worker_user_id
    FROM public.worker_profiles wp
    WHERE wp.id = NEW.worker_profile_id;

    -- Get Owner user_id
    SELECT created_by INTO v_owner_user_id
    FROM public.businesses
    WHERE id = NEW.business_id;

    v_payload := jsonb_build_object(
      'booking_id', NEW.id,
      'job_id', NEW.job_id,
      'job_title', v_job.title,
      'checkin_code', NEW.checkin_code,
      'shift_date', v_job.shift_date,
      'agreed_wage', NEW.agreed_wage,
      'entity_type', 'booking',
      'entity_id', NEW.id
    );

    -- 1. Notify Worker
    IF v_worker_user_id IS NOT NULL THEN
      v_event_key := 'booking_confirmed:worker:' || NEW.id;

      INSERT INTO public.notifications (
        user_id, event_type, title, body, data, entity_type, entity_id
      )
      VALUES (
        v_worker_user_id, 'booking_confirmed', 'बुकिंग स्वीकृत! (Booking Confirmed)',
        '"' || v_job.title || '" कार्य हेतु आपकी बुकिंग पुष्ट हो गई है। ड्यूटी पास पिन: ' || NEW.checkin_code,
        v_payload, 'booking', NEW.id
      );

      INSERT INTO public.notification_outbox (
        event_key, event_type, recipient_user_id, title, body, payload, notification_channel
      )
      VALUES (
        v_event_key, 'booking_confirmed', v_worker_user_id,
        'बुकिंग स्वीकृत! (Booking Confirmed)',
        '"' || v_job.title || '" कार्य हेतु आपकी बुकिंग पुष्ट हो गई है। ड्यूटी पास पिन: ' || NEW.checkin_code,
        v_payload, 'booking_updates'
      )
      ON CONFLICT (event_key) DO NOTHING;
    END IF;

    -- 2. Notify Owner
    IF v_owner_user_id IS NOT NULL THEN
      v_event_key := 'booking_confirmed:owner:' || NEW.id;

      INSERT INTO public.notifications (
        user_id, event_type, title, body, data, entity_type, entity_id
      )
      VALUES (
        v_owner_user_id, 'booking_confirmed', 'कार्यकर्ता बुकिंग पुष्ट (Staff Confirmed)',
        '"' || v_job.title || '" हेतु एक कार्यकर्ता पुष्ट हो गया है।',
        v_payload, 'roster', NEW.job_id
      );

      INSERT INTO public.notification_outbox (
        event_key, event_type, recipient_user_id, title, body, payload, notification_channel
      )
      VALUES (
        v_event_key, 'booking_confirmed', v_owner_user_id,
        'कार्यकर्ता बुकिंग पुष्ट (Staff Confirmed)',
        '"' || v_job.title || '" हेतु एक कार्यकर्ता पुष्ट हो गया है।',
        v_payload, 'booking_updates'
      )
      ON CONFLICT (event_key) DO NOTHING;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.schedule_shift_reminders()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rec RECORD;
  v_now_ist TIMESTAMPTZ := NOW() AT TIME ZONE 'Asia/Kolkata';
  v_shift_ts TIMESTAMPTZ;
  v_diff_mins INT;
  v_24h_count INT := 0;
  v_2h_count INT := 0;
  v_event_key TEXT;
  v_title TEXT;
  v_body TEXT;
  v_payload JSONB;
BEGIN
  -- Evaluate confirmed bookings on upcoming active jobs
  FOR v_rec IN
    SELECT
      b.id AS booking_id,
      b.job_id,
      b.checkin_code,
      j.title AS job_title,
      j.venue_name,
      j.locality,
      j.shift_date,
      j.start_time,
      wp.user_id AS worker_user_id,
      biz.created_by AS owner_user_id,
      COALESCE(np_w.shift_reminders, TRUE) AS worker_opt_in,
      COALESCE(np_o.shift_reminders, TRUE) AS owner_opt_in
    FROM public.bookings b
    JOIN public.jobs j ON j.id = b.job_id
    JOIN public.businesses biz ON biz.id = b.business_id
    JOIN public.worker_profiles wp ON wp.id = b.worker_profile_id
    LEFT JOIN public.notification_preferences np_w ON np_w.user_id = wp.user_id
    LEFT JOIN public.notification_preferences np_o ON np_o.user_id = biz.created_by
    WHERE b.status = 'confirmed'
      AND j.status = 'published'
      AND j.shift_date >= (v_now_ist::DATE)
  LOOP
    -- Calculate scheduled shift timestamp in Asia/Kolkata
    v_shift_ts := (v_rec.shift_date || ' ' || v_rec.start_time)::TIMESTAMP AT TIME ZONE 'Asia/Kolkata';
    v_diff_mins := EXTRACT(EPOCH FROM (v_shift_ts - NOW())) / 60;

    -- Reminders:
    -- 24h Window: [1380m, 1470m] (between 23h and 24.5h)
    -- 2h Window: [90m, 150m] (between 1.5h and 2.5h)

    IF v_diff_mins >= 1380 AND v_diff_mins <= 1470 THEN
      -- 24 Hour Reminder for Worker
      IF v_rec.worker_opt_in THEN
        v_event_key := 'shift_reminder_24h:worker:' || v_rec.booking_id;
        v_title := 'कल आपकी ड्यूटी है! (Shift Tomorrow)';
        v_body := 'कल ' || v_rec.shift_date || ' को ' || v_rec.job_title || ' हेतु आपकी शिफ्ट है। समय: ' || SUBSTRING(v_rec.start_time::TEXT FROM 1 FOR 5);

        v_payload := jsonb_build_object(
          'booking_id', v_rec.booking_id,
          'job_id', v_rec.job_id,
          'shift_date', v_rec.shift_date,
          'start_time', v_rec.start_time,
          'reminder_tier', '24h',
          'entity_type', 'booking',
          'entity_id', v_rec.booking_id
        );

        INSERT INTO public.notification_outbox (
          event_key, event_type, recipient_user_id, title, body, payload, notification_channel
        ) VALUES (
          v_event_key, 'shift_reminder', v_rec.worker_user_id, v_title, v_body, v_payload, 'shift_reminders'
        ) ON CONFLICT (event_key) DO NOTHING;
        IF FOUND THEN
          INSERT INTO public.notifications (
            user_id, event_type, title, body, data, entity_type, entity_id
          ) VALUES (
            v_rec.worker_user_id, 'shift_reminder', v_title, v_body, v_payload, 'booking', v_rec.booking_id
          );
          v_24h_count := v_24h_count + 1;
        END IF;
      END IF;

    ELSIF v_diff_mins >= 90 AND v_diff_mins <= 150 THEN
      -- 2 Hour Reminder for Worker
      IF v_rec.worker_opt_in THEN
        v_event_key := 'shift_reminder_2h:worker:' || v_rec.booking_id;
        v_title := 'शिफ्ट 2 घंटे में शुरू होगी! (Shift in 2h)';
        v_body := 'आपकी ड्यूटी 2 घंटे में शुरू होगी। स्थल: ' || COALESCE(v_rec.venue_name, v_rec.locality) || '। गेट पास पिन: ' || v_rec.checkin_code;

        v_payload := jsonb_build_object(
          'booking_id', v_rec.booking_id,
          'job_id', v_rec.job_id,
          'checkin_code', v_rec.checkin_code,
          'reminder_tier', '2h',
          'entity_type', 'booking',
          'entity_id', v_rec.booking_id
        );

        INSERT INTO public.notification_outbox (
          event_key, event_type, recipient_user_id, title, body, payload, notification_channel
        ) VALUES (
          v_event_key, 'shift_reminder', v_rec.worker_user_id, v_title, v_body, v_payload, 'shift_reminders'
        ) ON CONFLICT (event_key) DO NOTHING;
        IF FOUND THEN
          INSERT INTO public.notifications (
            user_id, event_type, title, body, data, entity_type, entity_id
          ) VALUES (
            v_rec.worker_user_id, 'shift_reminder', v_title, v_body, v_payload, 'booking', v_rec.booking_id
          );
          v_2h_count := v_2h_count + 1;
        END IF;
      END IF;

      -- 2 Hour Reminder for Owner
      IF v_rec.owner_opt_in AND v_rec.owner_user_id IS NOT NULL THEN
        v_event_key := 'shift_reminder_2h:owner:' || v_rec.booking_id;
        v_title := 'कर्मचारी शिफ्ट 2 घंटे में! (Staff Roster Alert)';
        v_body := '"' || v_rec.job_title || '" हेतु कर्मचारी 2 घंटे में वेन्यू पर उपस्थित होंगे। गेट पर 4-अंकीय पिन से उपस्थिति दर्ज करें।';

        v_payload := jsonb_build_object(
          'job_id', v_rec.job_id,
          'booking_id', v_rec.booking_id,
          'reminder_tier', '2h',
          'entity_type', 'roster',
          'entity_id', v_rec.job_id
        );

        INSERT INTO public.notification_outbox (
          event_key, event_type, recipient_user_id, title, body, payload, notification_channel
        ) VALUES (
          v_event_key, 'shift_reminder', v_rec.owner_user_id, v_title, v_body, v_payload, 'shift_reminders'
        ) ON CONFLICT (event_key) DO NOTHING;
        IF FOUND THEN
          INSERT INTO public.notifications (
            user_id, event_type, title, body, data, entity_type, entity_id
          ) VALUES (
            v_rec.owner_user_id, 'shift_reminder', v_title, v_body, v_payload, 'roster', v_rec.job_id
          );
        END IF;
      END IF;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'reminders_24h_queued', v_24h_count,
    'reminders_2h_queued', v_2h_count,
    'evaluated_at', NOW()
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_available_jobs_for_worker(
  p_category_id UUID DEFAULT NULL,
  p_locality TEXT DEFAULT NULL,
  p_shift_date DATE DEFAULT NULL,
  p_min_wage NUMERIC DEFAULT NULL,
  p_max_wage NUMERIC DEFAULT NULL,
  p_food_provided BOOLEAN DEFAULT NULL,
  p_transport_provided BOOLEAN DEFAULT NULL,
  p_skill_ids UUID[] DEFAULT NULL,
  p_limit INT DEFAULT 20,
  p_offset INT DEFAULT 0
)
RETURNS TABLE (
  id UUID,
  business_id UUID,
  business_name TEXT,
  business_locality TEXT,
  business_category TEXT,
  category_id UUID,
  category_name TEXT,
  title VARCHAR,
  description TEXT,
  venue_name VARCHAR,
  reporting_address TEXT,
  locality VARCHAR,
  city VARCHAR,
  shift_date DATE,
  start_time TIME,
  end_time TIME,
  is_overnight BOOLEAN,
  workers_needed INT,
  workers_confirmed INT,
  wage_amount NUMERIC,
  wage_rate_unit VARCHAR,
  payment_instructions TEXT,
  food_provided BOOLEAN,
  food_details TEXT,
  transport_provided BOOLEAN,
  transport_details TEXT,
  special_instructions TEXT,
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ,
  skills JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    j.id,
    j.business_id,
    b.name::text AS business_name,
    b.locality::text AS business_locality,
    b.business_type::TEXT AS business_category,
    j.category_id,
    c.name::text AS category_name,
    j.title,
    j.description,
    j.venue_name,
    j.reporting_address,
    j.locality,
    j.city,
    j.shift_date,
    j.start_time,
    j.end_time,
    j.is_overnight,
    j.workers_needed,
    j.workers_confirmed,
    j.wage_amount,
    j.wage_rate_unit,
    j.payment_instructions,
    j.food_provided,
    j.food_details,
    j.transport_provided,
    j.transport_details,
    j.special_instructions,
    j.published_at,
    j.created_at,
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', s.id,
            'name', s.name
          )
        )
        FROM public.job_skills js
        JOIN public.skills s ON s.id = js.skill_id
        WHERE js.job_id = j.id
      ),
      '[]'::jsonb
    ) AS skills
  FROM public.jobs j
  JOIN public.businesses b ON b.id = j.business_id
  JOIN public.categories c ON c.id = j.category_id
  WHERE j.status = 'published'
    AND b.verification_status = 'verified'
    AND (p_category_id IS NULL OR j.category_id = p_category_id)
    AND (p_locality IS NULL OR p_locality = '' OR j.locality ILIKE '%' || p_locality || '%')
    AND (p_shift_date IS NULL OR j.shift_date = p_shift_date)
    AND (p_min_wage IS NULL OR j.wage_amount >= p_min_wage)
    AND (p_max_wage IS NULL OR j.wage_amount <= p_max_wage)
    AND (p_food_provided IS NULL OR j.food_provided = p_food_provided)
    AND (p_transport_provided IS NULL OR j.transport_provided = p_transport_provided)
    AND (
      p_skill_ids IS NULL OR array_length(p_skill_ids, 1) IS NULL OR
      EXISTS (
        SELECT 1 FROM public.job_skills js2
        WHERE js2.job_id = j.id AND js2.skill_id = ANY(p_skill_ids)
      )
    )
  ORDER BY j.shift_date ASC, j.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_owner_jobs(
  p_business_id UUID,
  p_status_filter TEXT DEFAULT NULL,
  p_limit INT DEFAULT 30,
  p_offset INT DEFAULT 0
)
RETURNS TABLE (
  id UUID,
  business_id UUID,
  category_id UUID,
  category_name TEXT,
  title VARCHAR,
  description TEXT,
  venue_name VARCHAR,
  reporting_address TEXT,
  locality VARCHAR,
  shift_date DATE,
  start_time TIME,
  end_time TIME,
  is_overnight BOOLEAN,
  workers_needed INT,
  workers_confirmed INT,
  wage_amount NUMERIC,
  wage_rate_unit VARCHAR,
  food_provided BOOLEAN,
  transport_provided BOOLEAN,
  special_instructions TEXT,
  is_first_job BOOLEAN,
  status public.job_status,
  admin_rejection_reason TEXT,
  created_at TIMESTAMPTZ,
  published_at TIMESTAMPTZ,
  skills JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id UUID := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- Validate ownership
  IF NOT EXISTS (
    SELECT 1 FROM public.businesses b
    WHERE b.id = p_business_id AND (
      b.created_by = v_user_id OR
      EXISTS (
        SELECT 1 FROM public.business_members bm
        WHERE bm.business_id = p_business_id AND bm.user_id = v_user_id
      )
    )
  ) AND NOT EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = v_user_id AND ur.role = 'admin'
  ) THEN
    RAISE EXCEPTION 'Not authorized to view jobs for this business.';
  END IF;

  RETURN QUERY
  SELECT
    j.id,
    j.business_id,
    j.category_id,
    c.name::text AS category_name,
    j.title,
    j.description,
    j.venue_name,
    j.reporting_address,
    j.locality,
    j.shift_date,
    j.start_time,
    j.end_time,
    j.is_overnight,
    j.workers_needed,
    j.workers_confirmed,
    j.wage_amount,
    j.wage_rate_unit,
    j.food_provided,
    j.transport_provided,
    j.special_instructions,
    j.is_first_job,
    j.status,
    j.admin_rejection_reason,
    j.created_at,
    j.published_at,
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', s.id,
            'name', s.name
          )
        )
        FROM public.job_skills js
        JOIN public.skills s ON s.id = js.skill_id
        WHERE js.job_id = j.id
      ),
      '[]'::jsonb
    ) AS skills
  FROM public.jobs j
  JOIN public.categories c ON c.id = j.category_id
  WHERE j.business_id = p_business_id
    AND (
      p_status_filter IS NULL OR
      p_status_filter = 'all' OR
      j.status::TEXT = p_status_filter
    )
  ORDER BY j.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;
