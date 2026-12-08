import { NextResponse } from 'next/server';
import { verifyAdminRequest } from '@/lib/admin-auth-server';

export async function GET(req: Request) {
  const auth = await verifyAdminRequest(req);
  if (!auth.ok) {
    return NextResponse.json({ error: auth.error }, { status: auth.status });
  }

  const { supabaseAdmin } = auth;
  const todayStr = new Date().toISOString().slice(0, 10);

  const [workersRes, ownersRes, bizRes, jobsRes, bookingsRes, attRes, complaintsRes] =
    await Promise.all([
      supabaseAdmin.from('worker_profiles').select('id, status, review_status'),
      supabaseAdmin.from('user_roles').select('id', { count: 'exact', head: true }).eq('role', 'owner'),
      supabaseAdmin.from('businesses').select('id, verification_status'),
      supabaseAdmin.from('jobs').select('id, status, shift_date'),
      supabaseAdmin.from('bookings').select('id, status'),
      supabaseAdmin.from('attendance_records').select('id, attendance_status'),
      supabaseAdmin.from('complaints').select('id, complaint_status'),
    ]);

  if ([workersRes, ownersRes, bizRes, jobsRes, bookingsRes, attRes, complaintsRes].some(r => r.error)) {
    return NextResponse.json({ error: 'Metrics unavailable.' }, { status: 503 });
  }
  const workers = workersRes.data || [];
  const businesses = bizRes.data || [];
  const jobs = jobsRes.data || [];
  const bookings = bookingsRes.data || [];
  const attendance = attRes.data || [];
  const complaints = complaintsRes.data || [];

  const metrics = {
    users: {
      total_workers: workers.length,
      active_workers: workers.filter((w) => w.status === 'active').length,
      suspended_workers: workers.filter((w) => w.status === 'suspended').length,
      unreviewed_workers: workers.filter((w) => !w.review_status || w.review_status === 'not_reviewed')
        .length,
      total_owners: ownersRes.count || 0,
      total_businesses: businesses.length,
      verified_businesses: businesses.filter((b) => b.verification_status === 'verified').length,
      pending_business_verifications: businesses.filter(
        (b) => b.verification_status === 'pending' || b.verification_status === 'under_review'
      ).length,
    },
    jobs: {
      total_jobs: jobs.length,
      draft_jobs: jobs.filter((j) => j.status === 'draft').length,
      pending_approval_jobs: jobs.filter((j) => j.status === 'pending_admin_approval').length,
      published_jobs: jobs.filter((j) => j.status === 'published').length,
      completed_jobs: jobs.filter((j) => j.status === 'completed').length,
      cancelled_jobs: jobs.filter((j) => j.status === 'cancelled').length,
      expired_jobs: jobs.filter(
        (j) => j.status === 'published' && typeof j.shift_date === 'string' && j.shift_date < todayStr
      ).length,
    },
    bookings: {
      total_bookings: bookings.length,
      confirmed_bookings: bookings.filter((b) => b.status === 'confirmed').length,
      checked_in_bookings: bookings.filter((b) => b.status === 'checked_in').length,
      completed_bookings: bookings.filter((b) => b.status === 'completed').length,
      cancelled_bookings: bookings.filter(
        (b) => b.status === 'cancelled_by_worker' || b.status === 'cancelled_by_owner'
      ).length,
    },
    attendance: {
      total_records: attendance.length,
      present: attendance.filter((a) => a.attendance_status === 'present').length,
      absent: attendance.filter((a) => a.attendance_status === 'absent').length,
      no_show: attendance.filter((a) => a.attendance_status === 'no_show').length,
    },
    complaints: {
      total_complaints: complaints.length,
      open: complaints.filter((c) => c.complaint_status === 'open').length,
      under_review: complaints.filter((c) => c.complaint_status === 'under_review').length,
      resolved: complaints.filter((c) => c.complaint_status === 'resolved').length,
      dismissed: complaints.filter((c) => c.complaint_status === 'dismissed').length,
    },
  };

  return NextResponse.json({ metrics });
}
