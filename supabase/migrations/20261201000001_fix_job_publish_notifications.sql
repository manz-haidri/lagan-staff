CREATE OR REPLACE FUNCTION public.fn_on_job_published()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_worker RECORD;
  v_cat_name VARCHAR(100);
  v_title TEXT;
  v_body TEXT;
  v_event_key TEXT;
  v_payload JSONB;
BEGIN
  -- Only trigger when job successfully transitions to 'published'
  IF NEW.status = 'published' AND (OLD IS NULL OR OLD.status <> 'published') THEN
    SELECT name INTO v_cat_name FROM public.categories WHERE id = NEW.category_id;
    v_cat_name := COALESCE(v_cat_name, 'इवेंट कार्य');

    v_title := 'नया कार्य उपलब्ध! (New Job Available)';
    v_body := 'गाजीपुर के ' || COALESCE(NEW.locality, 'स्थानीय क्षेत्र') || ' में ' || v_cat_name || ' हेतु नया कार्य प्रकाशित हुआ है। मानदेय: ₹' || NEW.wage_amount::INT;

    -- Query active, eligible workers matching skills & locality whose preferences allow new job alerts
    FOR v_worker IN
      SELECT DISTINCT wp.user_id
      FROM public.worker_profiles wp
      LEFT JOIN public.notification_preferences np ON np.user_id = wp.user_id
      WHERE wp.status = 'active'
        AND COALESCE(np.new_job_alerts, TRUE) = TRUE
        -- Skill match: worker has skill required by the job OR belongs to job category
        AND (
          EXISTS (
            SELECT 1 FROM public.worker_skills ws
            JOIN public.job_skills js ON js.skill_id = ws.skill_id
            WHERE ws.worker_profile_id = wp.id AND js.job_id = NEW.id
          )
          OR wp.locality = NEW.locality
          OR wp.city = NEW.city
        )
      LIMIT 100 -- Guardrail batch limit for hyperlocal Ghazipur launch
    LOOP
      v_event_key := 'new_job:' || NEW.id || ':' || v_worker.user_id;

      v_payload := jsonb_build_object(
        'job_id', NEW.id,
        'category_name', v_cat_name,
        'locality', NEW.locality,
        'wage_amount', NEW.wage_amount,
        'shift_date', NEW.shift_date,
        'entity_type', 'job',
        'entity_id', NEW.id
      );

      -- 1. Insert In-App Notification (Idempotent)
      INSERT INTO public.notifications (
        user_id, event_type, title, body, data, entity_type, entity_id
      )
      VALUES (
        v_worker.user_id, 'new_job', v_title, v_body, v_payload, 'job', NEW.id
      );

      -- 2. Insert Outbox Entry for FCM Dispatch (Idempotent via UNIQUE event_key)
      INSERT INTO public.notification_outbox (
        event_key, event_type, recipient_user_id, title, body, payload, notification_channel
      )
      VALUES (
        v_event_key, 'new_job', v_worker.user_id, v_title, v_body, v_payload, 'job_alerts'
      )
      ON CONFLICT (event_key) DO NOTHING;
    END LOOP;
  END IF;

  RETURN NEW;
END;
$$;
