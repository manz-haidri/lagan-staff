-- ==============================================================================
-- LAGANSTAFF MIGRATION: Fix Admin RLS Policies & get_admin_dashboard_metrics()
-- Migration: 20261125000001_fix_admin_rls_and_metrics.sql
-- Fixes:
--   1. worker_profiles uses column `status` (not `account_status`)
--   2. Allow admins verified via public.is_admin_user() to SELECT profiles,
--      worker_profiles, worker_skills, businesses, and business_verification_documents.
-- ==============================================================================

-- 1. Allow admins to view all user profiles (full_name, phone) for moderation
DROP POLICY IF EXISTS "profiles_select_admin" ON public.profiles;
CREATE POLICY "profiles_select_admin"
ON public.profiles FOR SELECT
TO authenticated
USING (public.is_admin_user());

-- 2. Allow admins verified via admin_users OR user_roles to view worker_profiles & skills
DROP POLICY IF EXISTS "worker_profiles_select_own" ON public.worker_profiles;
CREATE POLICY "worker_profiles_select_own"
ON public.worker_profiles FOR SELECT
TO authenticated
USING (user_id = auth.uid() OR public.is_admin_user());

DROP POLICY IF EXISTS "worker_skills_select_own" ON public.worker_skills;
CREATE POLICY "worker_skills_select_own"
ON public.worker_skills FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.worker_profiles wp
    WHERE wp.id = worker_profile_id AND wp.user_id = auth.uid()
  )
  OR public.is_admin_user()
);

-- 3. Allow admins verified via admin_users OR user_roles to view pending/draft businesses & docs
DROP POLICY IF EXISTS "businesses_select_policy" ON public.businesses;
CREATE POLICY "businesses_select_policy"
ON public.businesses FOR SELECT
TO authenticated
USING (
  created_by = auth.uid() OR
  EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = id AND bm.user_id = auth.uid()) OR
  public.is_admin_user() OR
  verification_status = 'verified'
);

DROP POLICY IF EXISTS "business_docs_select" ON public.business_verification_documents;
CREATE POLICY "business_docs_select"
ON public.business_verification_documents FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.businesses b
    WHERE b.id = business_id
      AND (
        b.created_by = auth.uid()
        OR EXISTS (SELECT 1 FROM public.business_members bm WHERE bm.business_id = b.id AND bm.user_id = auth.uid())
      )
  )
  OR public.is_admin_user()
);

-- 4. Fix get_admin_dashboard_metrics() to use wp.status (instead of wp.account_status)
CREATE OR REPLACE FUNCTION public.get_admin_dashboard_metrics()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_result JSONB;
BEGIN
  IF NOT public.is_admin_user() THEN
    RAISE EXCEPTION 'Unauthorized: Administrator access required.';
  END IF;

  SELECT jsonb_build_object(
    'users', (
      SELECT jsonb_build_object(
        'total_workers', COUNT(wp.id),
        'active_workers', COUNT(wp.id) FILTER (WHERE wp.status = 'active'),
        'suspended_workers', COUNT(wp.id) FILTER (WHERE wp.status = 'suspended'),
        'unreviewed_workers', COUNT(wp.id) FILTER (WHERE wp.review_status = 'not_reviewed'),
        'total_owners', (SELECT COUNT(*) FROM public.user_roles WHERE role = 'owner'),
        'total_businesses', (SELECT COUNT(*) FROM public.businesses),
        'verified_businesses', (SELECT COUNT(*) FROM public.businesses WHERE verification_status = 'verified'),
        'pending_business_verifications', (SELECT COUNT(*) FROM public.businesses WHERE verification_status IN ('pending', 'under_review'))
      )
      FROM public.worker_profiles wp
    ),
    'jobs', (
      SELECT jsonb_build_object(
        'total_jobs', COUNT(j.id),
        'draft_jobs', COUNT(j.id) FILTER (WHERE j.status = 'draft'),
        'pending_approval_jobs', COUNT(j.id) FILTER (WHERE j.status = 'pending_admin_approval'),
        'published_jobs', COUNT(j.id) FILTER (WHERE j.status = 'published'),
        'completed_jobs', COUNT(j.id) FILTER (WHERE j.status = 'completed'),
        'cancelled_jobs', COUNT(j.id) FILTER (WHERE j.status = 'cancelled'),
        'expired_jobs', COUNT(j.id) FILTER (WHERE j.status = 'published' AND j.shift_date < CURRENT_DATE)
      )
      FROM public.jobs j
    ),
    'bookings', (
      SELECT jsonb_build_object(
        'total_bookings', COUNT(b.id),
        'confirmed_bookings', COUNT(b.id) FILTER (WHERE b.status = 'confirmed'),
        'checked_in_bookings', COUNT(b.id) FILTER (WHERE b.status = 'checked_in'),
        'completed_bookings', COUNT(b.id) FILTER (WHERE b.status = 'completed'),
        'cancelled_bookings', COUNT(b.id) FILTER (WHERE b.status IN ('cancelled_by_worker', 'cancelled_by_owner'))
      )
      FROM public.bookings b
    ),
    'attendance', (
      SELECT jsonb_build_object(
        'total_records', COUNT(ar.id),
        'present', COUNT(ar.id) FILTER (WHERE ar.attendance_status = 'present'),
        'absent', COUNT(ar.id) FILTER (WHERE ar.attendance_status = 'absent'),
        'no_show', COUNT(ar.id) FILTER (WHERE ar.attendance_status = 'no_show')
      )
      FROM public.attendance_records ar
    ),
    'complaints', (
      SELECT jsonb_build_object(
        'total_complaints', COUNT(c.id),
        'open', COUNT(c.id) FILTER (WHERE c.complaint_status = 'open'),
        'under_review', COUNT(c.id) FILTER (WHERE c.complaint_status = 'under_review'),
        'resolved', COUNT(c.id) FILTER (WHERE c.complaint_status = 'resolved'),
        'dismissed', COUNT(c.id) FILTER (WHERE c.complaint_status = 'dismissed')
      )
      FROM public.complaints c
    )
  ) INTO v_result;

  RETURN v_result;
END;
$$;
