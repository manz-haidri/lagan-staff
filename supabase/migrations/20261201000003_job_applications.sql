CREATE TABLE public.job_applications (
  job_id uuid NOT NULL REFERENCES public.jobs(id) ON DELETE CASCADE,
  worker_profile_id uuid NOT NULL REFERENCES public.worker_profiles(id) ON DELETE CASCADE,
  applied_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (job_id, worker_profile_id)
);
ALTER TABLE public.job_applications ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.job_applications FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.submit_job_application(p_job_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  worker public.worker_profiles%ROWTYPE;
  job public.jobs%ROWTYPE;
BEGIN
  SELECT * INTO worker FROM public.worker_profiles WHERE user_id = auth.uid() FOR SHARE;
  IF NOT FOUND OR worker.status <> 'active' THEN
    RAISE EXCEPTION 'An active worker profile is required.';
  END IF;
  SELECT * INTO job FROM public.jobs WHERE id = p_job_id FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This job is unavailable.'; END IF;
  IF EXISTS (SELECT 1 FROM public.job_applications a WHERE a.job_id = job.id AND a.worker_profile_id = worker.id) THEN
    RETURN;
  END IF;
  IF job.status <> 'published' OR job.shift_date < (now() AT TIME ZONE 'Asia/Kolkata')::date
     OR job.workers_confirmed >= job.workers_needed THEN
    RAISE EXCEPTION 'This job is no longer accepting applications.';
  END IF;
  INSERT INTO public.job_applications (job_id, worker_profile_id)
    VALUES (job.id, worker.id) ON CONFLICT DO NOTHING;
END;
$$;

CREATE FUNCTION public.has_applied_for_job(p_job_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (SELECT 1 FROM public.job_applications a
    JOIN public.worker_profiles w ON w.id = a.worker_profile_id
    WHERE a.job_id = p_job_id AND w.user_id = auth.uid());
$$;

CREATE FUNCTION public.get_job_applicants(p_job_id uuid)
RETURNS TABLE (worker_profile_id uuid, worker_name text, booking_status text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT w.id, p.full_name::text, booking.status::text FROM public.job_applications a
  JOIN public.worker_profiles w ON w.id = a.worker_profile_id
  JOIN public.profiles p ON p.id = w.user_id
  JOIN public.jobs j ON j.id = a.job_id
  JOIN public.businesses b ON b.id = j.business_id
  LEFT JOIN public.bookings booking ON booking.job_id = j.id AND booking.worker_profile_id = w.id
  WHERE j.id = p_job_id AND (b.created_by = auth.uid() OR EXISTS (
    SELECT 1 FROM public.business_members m WHERE m.business_id = b.id AND m.user_id = auth.uid()
  ))
  ORDER BY a.applied_at, a.worker_profile_id;
$$;

REVOKE ALL ON FUNCTION public.submit_job_application(uuid), public.has_applied_for_job(uuid),
  public.get_job_applicants(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_job_application(uuid), public.has_applied_for_job(uuid),
  public.get_job_applicants(uuid) TO authenticated;

CREATE FUNCTION public.confirm_job_applicant(p_job_id uuid, p_worker_profile_id uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  job public.jobs%ROWTYPE;
  booking_id uuid;
BEGIN
  SELECT j.* INTO job FROM public.jobs j JOIN public.businesses b ON b.id = j.business_id
    WHERE j.id = p_job_id AND (b.created_by = auth.uid() OR EXISTS (
      SELECT 1 FROM public.business_members m WHERE m.business_id = b.id AND m.user_id = auth.uid()
    )) FOR UPDATE OF j;
  IF NOT FOUND THEN RAISE EXCEPTION 'Only this business can confirm an applicant.'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.job_applications a WHERE a.job_id = job.id
      AND a.worker_profile_id = p_worker_profile_id) THEN
    RAISE EXCEPTION 'Application not found.';
  END IF;
  SELECT b.id INTO booking_id FROM public.bookings b WHERE b.job_id = job.id
    AND b.worker_profile_id = p_worker_profile_id;
  IF FOUND THEN RETURN booking_id; END IF;
  IF job.status <> 'published' OR job.shift_date < (now() AT TIME ZONE 'Asia/Kolkata')::date
      OR job.workers_confirmed >= job.workers_needed THEN
    RAISE EXCEPTION 'This shift is closed or full.';
  END IF;
  PERFORM 1 FROM public.worker_profiles w WHERE w.id = p_worker_profile_id AND w.status = 'active' FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'This worker is unavailable.'; END IF;
  INSERT INTO public.bookings (job_id, business_id, worker_profile_id, agreed_wage)
    VALUES (job.id, job.business_id, p_worker_profile_id, job.wage_amount) RETURNING id INTO booking_id;
  UPDATE public.jobs SET workers_confirmed = workers_confirmed + 1 WHERE id = job.id;
  RETURN booking_id;
END;
$$;
REVOKE ALL ON FUNCTION public.confirm_job_applicant(uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_job_applicant(uuid,uuid) TO authenticated;
