import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminNoShowRecord {
  id: string;
  booking_id: string;
  worker_id: string;
  worker_name: string;
  worker_phone: string;
  business_id: string;
  business_name: string;
  job_id: string;
  job_title: string;
  shift_date: string;
  marked_at: string;
  notes?: string | null;
  worker_total_no_shows: number;
}

export async function fetchAdminNoShows(filters?: {
  search?: string;
  businessId?: string;
}): Promise<AdminNoShowRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const { data, error } = await supabase
      .from('attendance_records')
      .select(
        'id, booking_id, job_id, worker_profile_id, attendance_status, marked_at, notes, jobs(title, shift_date, business_id, businesses(name)), worker_profiles(user_id, profiles!user_id(full_name, phone))'
      )
      .eq('attendance_status', 'no_show')
      .order('marked_at', { ascending: false });

    if (error) throw error;
    if (!data) return [];

    let result = (data as unknown[]).map((item: unknown) => {
      const raw = item as {
        id: string;
        booking_id: string;
        job_id: string;
        worker_profile_id: string;
        marked_at: string;
        notes?: string | null;
        jobs?: { title?: string; shift_date?: string; business_id?: string; businesses?: { name?: string } };
        worker_profiles?: { profiles?: { full_name?: string; phone?: string } };
      };

      return {
        id: raw.id,
        booking_id: raw.booking_id,
        worker_id: raw.worker_profile_id,
        worker_name: raw.worker_profiles?.profiles?.full_name || 'कार्यकर्ता',
        worker_phone: raw.worker_profiles?.profiles?.phone || '-',
        business_id: raw.jobs?.business_id || '',
        business_name: raw.jobs?.businesses?.name || 'आयोजक',
        job_id: raw.job_id,
        job_title: raw.jobs?.title || 'शिफ्ट',
        shift_date: raw.jobs?.shift_date || '',
        marked_at: raw.marked_at,
        notes: raw.notes,
        worker_total_no_shows: 1,
      };
    });

    if (filters?.businessId && filters.businessId !== 'all') {
      result = result.filter((ns) => ns.business_id === filters.businessId);
    }
    if (filters?.search) {
      const q = filters.search.toLowerCase();
      result = result.filter(
        (ns) =>
          ns.worker_name.toLowerCase().includes(q) ||
          ns.business_name.toLowerCase().includes(q) ||
          ns.job_title.toLowerCase().includes(q)
      );
    }

    return result;
  } catch (err) {
    console.error('[NoShowService] Fetch error:', err);
    return [];
  }
}
