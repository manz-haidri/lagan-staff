import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminBookingRecord {
  id: string;
  job_id: string;
  job_title: string;
  venue_name: string;
  reporting_address: string;
  shift_date: string;
  shift_time: string;
  locality: string;
  worker_profile_id: string;
  worker_name: string;
  worker_phone: string;
  worker_locality: string;
  business_id: string;
  business_name: string;
  business_type: string;
  business_contact_phone: string;
  status: 'confirmed' | 'checked_in' | 'completed' | 'cancelled_by_worker' | 'cancelled_by_owner' | 'no_show';
  agreed_wage: number;
  checkin_code: string;
  attendance_status: 'pending' | 'checked_in' | 'present' | 'absent' | 'no_show';
  check_in_time: string | null;
  work_completion_status: 'pending' | 'completed';
  completed_at: string | null;
  owner_notes?: string | null;
  confirmed_at: string;
  created_at: string;
}

export async function fetchMasterBookingsList(params?: {
  search?: string;
  status?: string;
  limit?: number;
}): Promise<AdminBookingRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const {
      data: { session },
    } = await supabase.auth.getSession();

    let mapped: AdminBookingRecord[] | null = null;

    if (session?.access_token) {
      const res = await fetch('/api/admin/records?type=bookings', {
        headers: { Authorization: `Bearer ${session.access_token}` },
        cache: 'no-store',
      });
      if (res.ok) {
        const json = (await res.json()) as { records?: AdminBookingRecord[] };
        mapped = json.records || [];
      }
    }

    if (!mapped) {
      const { data, error } = await supabase
        .from('bookings')
        .select(`
          *,
          jobs (
            title, venue_name, reporting_address, shift_date, start_time, end_time, locality, wage_amount
          ),
          worker_profiles (
            id, user_id, locality, profiles!user_id ( full_name, phone )
          ),
          businesses (
            id, name, business_type, contact_phone
          ),
          attendance_records (
            attendance_status, check_in_at, completion_status, completed_at, notes
          )
        `)
        .order('created_at', { ascending: false });

      if (error || !data) {
        return [];
      }

      mapped = data.map((row) => {
        const job = (row.jobs as Record<string, unknown>) || {};
        const worker = (row.worker_profiles as Record<string, unknown>) || {};
        const workerProf = (worker.profiles as Record<string, unknown>) || {};
        const biz = (row.businesses as Record<string, unknown>) || {};
        const related = row.attendance_records as unknown;
        const att = ((Array.isArray(related) ? related[0] : related) ?? {}) as Record<string, unknown>;

        return {
          id: String(row.id),
          job_id: String(row.job_id),
          job_title: String(job.title || 'कार्य'),
          venue_name: String(job.venue_name || 'वेन्यू'),
          reporting_address: String(job.reporting_address || ''),
          shift_date: String(job.shift_date || ''),
          shift_time: `${String(job.start_time || '').substring(0, 5)} - ${String(job.end_time || '').substring(0, 5)}`,
          locality: String(job.locality || 'Ghazipur'),
          worker_profile_id: String(row.worker_profile_id),
          worker_name: String(workerProf.full_name || 'श्रमिक'),
          worker_phone: String(workerProf.phone || ''),
          worker_locality: String(worker.locality || 'Ghazipur'),
          business_id: String(row.business_id),
          business_name: String(biz.name || 'व्यवसाय'),
          business_type: String(biz.business_type || 'other'),
          business_contact_phone: String(biz.contact_phone || ''),
          status: (row.status as AdminBookingRecord['status']) || 'confirmed',
          agreed_wage: Number(row.agreed_wage || 0),
          checkin_code: String(row.checkin_code || '----'),
          attendance_status: (att.attendance_status as AdminBookingRecord['attendance_status']) || 'pending',
          check_in_time: (att.check_in_at as string) || null,
          work_completion_status: (att.completion_status as AdminBookingRecord['work_completion_status']) || 'pending',
          completed_at: (att.completed_at as string) || null,
          owner_notes: (att.notes as string) || null,
          confirmed_at: String(row.confirmed_at || row.created_at),
          created_at: String(row.created_at),
        };
      });
    }

    let filtered = mapped;
    if (params?.status && params.status !== 'all') {
      filtered = filtered.filter((b) => b.status === params.status);
    }

    if (params?.search) {
      const q = params.search.toLowerCase();
      filtered = filtered.filter(
        (b) =>
          b.worker_name.toLowerCase().includes(q) ||
          b.worker_phone.includes(q) ||
          b.job_title.toLowerCase().includes(q) ||
          b.business_name.toLowerCase().includes(q) ||
          b.checkin_code.includes(q)
      );
    }

    if (params?.limit) {
      filtered = filtered.slice(0, params.limit);
    }

    return filtered;
  } catch (err) {
    console.warn('[Admin] fetchMasterBookingsList error:', err);
    return [];
  }
}

export async function fetchBookingDetail(id: string): Promise<AdminBookingRecord | null> {
  const list = await fetchMasterBookingsList();
  const found = list.find((b) => b.id === id);
  return found || null;
}
