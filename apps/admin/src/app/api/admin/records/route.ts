import { NextResponse } from 'next/server';
import { verifyAdminRequest } from '@/lib/admin-auth-server';

export async function GET(req: Request) {
  const auth = await verifyAdminRequest(req);
  if (!auth.ok) {
    return NextResponse.json({ error: auth.error }, { status: auth.status });
  }

  const { supabaseAdmin } = auth;
  const { searchParams } = new URL(req.url);
  const type = searchParams.get('type');

  if (type === 'workers') {
    const [{ data: workers, error }, { data: profiles }] = await Promise.all([
      supabaseAdmin
        .from('worker_profiles')
        .select('*, worker_skills(skills(name))')
        .order('created_at', { ascending: false }),
      supabaseAdmin.from('profiles').select('id, full_name, phone'),
    ]);

    if (error) {
      return NextResponse.json({ error: 'Records unavailable.' }, { status: 500 });
    }

    const profileMap = new Map(
      (profiles || []).map((p) => [p.id as string, { full_name: p.full_name, phone: p.phone }])
    );

    const records = (workers || []).map((item) => {
      const prof = profileMap.get(item.user_id as string);
      const skills = ((item.worker_skills as Array<{ skills?: { name?: string } }>) || [])
        .map((ws) => ws.skills?.name)
        .filter(Boolean) as string[];

      return {
        id: item.id,
        user_id: item.user_id,
        full_name: prof?.full_name || 'Worker',
        mobile_number: prof?.phone || '-',
        locality: item.locality || 'Ghazipur',
        city: item.city || 'Ghazipur',
        pincode: item.pincode,
        account_status: item.status === 'suspended' ? 'suspended' : 'active',
        review_status: item.review_status || 'not_reviewed',
        review_notes: item.review_notes,
        reviewed_at: item.reviewed_at,
        selfie_url: item.selfie_storage_path || null,
        created_at: item.created_at,
        skills,
        shifts_completed: 0,
      };
    });

    return NextResponse.json({ records });
  }

  if (type === 'owners') {
    const [{ data: ownersData, error }, { data: profiles }, { data: businesses }, { data: jobs }] =
      await Promise.all([
        supabaseAdmin.from('user_roles').select('user_id').eq('role', 'owner'),
        supabaseAdmin.from('profiles').select('id, full_name, phone, created_at'),
        supabaseAdmin
          .from('businesses')
          .select('id, created_by, name, business_type, verification_status, locality'),
        supabaseAdmin.from('jobs').select('id, created_by'),
      ]);

    if (error) {
      return NextResponse.json({ error: 'Records unavailable.' }, { status: 500 });
    }

    const profileMap = new Map((profiles || []).map((p) => [p.id as string, p]));
    const bizByOwner = new Map<string, Array<Record<string, unknown>>>();
    for (const b of businesses || []) {
      const key = b.created_by as string;
      const list = bizByOwner.get(key) || [];
      list.push(b);
      bizByOwner.set(key, list);
    }

    const jobCountByOwner = new Map<string, number>();
    for (const j of jobs || []) {
      const key = j.created_by as string;
      jobCountByOwner.set(key, (jobCountByOwner.get(key) || 0) + 1);
    }

    const records = (ownersData || []).map((o) => {
      const uId = o.user_id as string;
      const prof = profileMap.get(uId);
      const ownerBusinesses = bizByOwner.get(uId) || [];
      return {
        user_id: uId,
        full_name: prof?.full_name || 'Owner',
        mobile_number: prof?.phone || '-',
        created_at: prof?.created_at || new Date().toISOString(),
        businesses_count: ownerBusinesses.length,
        total_jobs_posted: jobCountByOwner.get(uId) || 0,
        businesses: ownerBusinesses,
      };
    });

    return NextResponse.json({ records });
  }

  if (type === 'businesses') {
    const { data, error } = await supabaseAdmin
      .from('businesses')
      .select('*, business_verification_documents(*)')
      .order('created_at', { ascending: false });

    if (error) {
      return NextResponse.json({ error: 'Records unavailable.' }, { status: 500 });
    }

    const records = (data || []).map((item) => ({
      ...item,
      documents: item.business_verification_documents || [],
    }));

    return NextResponse.json({ records });
  }

  if (type === 'bookings') {
    const [{ data, error }, { data: profiles }] = await Promise.all([
      supabaseAdmin
        .from('bookings')
        .select(`
          *,
          jobs (
            title, venue_name, reporting_address, shift_date, start_time, end_time, locality, wage_amount
          ),
          worker_profiles (
            id, user_id, locality
          ),
          businesses (
            id, name, business_type, contact_phone
          ),
          attendance_records (
            attendance_status, check_in_at, completion_status, completed_at, notes
          )
        `)
        .order('created_at', { ascending: false }),
      supabaseAdmin.from('profiles').select('id, full_name, phone'),
    ]);

    if (error) {
      return NextResponse.json({ error: 'Records unavailable.' }, { status: 500 });
    }

    const profileMap = new Map((profiles || []).map((p) => [p.id as string, p]));

    const records = (data || []).map((row) => {
      const job = (row.jobs as Record<string, unknown>) || {};
      const worker = (row.worker_profiles as Record<string, unknown>) || {};
      const workerProf = profileMap.get(String(worker.user_id || ''));
      const biz = (row.businesses as Record<string, unknown>) || {};
      const related = row.attendance_records as unknown;
        const att = ((Array.isArray(related) ? related[0] : related) ?? {}) as Record<string, unknown>;

      return {
        id: String(row.id),
        job_id: String(row.job_id),
        job_title: String(job.title || 'Shift'),
        venue_name: String(job.venue_name || 'Venue'),
        reporting_address: String(job.reporting_address || ''),
        shift_date: String(job.shift_date || ''),
        shift_time: `${String(job.start_time || '').substring(0, 5)} - ${String(job.end_time || '').substring(0, 5)}`,
        locality: String(job.locality || 'Ghazipur'),
        worker_profile_id: String(row.worker_profile_id),
        worker_name: String(workerProf?.full_name || 'Worker'),
        worker_phone: String(workerProf?.phone || ''),
        worker_locality: String(worker.locality || 'Ghazipur'),
        business_id: String(row.business_id),
        business_name: String(biz.name || 'Business'),
        business_type: String(biz.business_type || 'other'),
        business_contact_phone: String(biz.contact_phone || ''),
        status: row.status || 'confirmed',
        agreed_wage: Number(row.agreed_wage || 0),
        checkin_code: String(row.checkin_code || '----'),
        attendance_status: att.attendance_status || 'pending',
        check_in_time: (att.check_in_at as string) || null,
        work_completion_status: att.completion_status || 'pending',
        completed_at: (att.completed_at as string) || null,
        owner_notes: (att.notes as string) || null,
        confirmed_at: String(row.confirmed_at || row.created_at),
        created_at: String(row.created_at),
      };
    });

    return NextResponse.json({ records });
  }

  return NextResponse.json({ error: 'Unsupported records type.' }, { status: 400 });
}
