import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminWorkerRecord {
  id: string;
  user_id: string;
  full_name: string;
  mobile_number: string;
  locality: string;
  city: string;
  pincode?: string;
  account_status: 'active' | 'suspended';
  review_status: 'not_reviewed' | 'reviewed' | 'needs_attention';
  review_notes?: string | null;
  reviewed_at?: string | null;
  selfie_url?: string | null;
  created_at: string;
  skills: string[];
  shifts_completed: number;
}

export async function fetchAdminWorkers(filters?: {
  accountStatus?: string;
  reviewStatus?: string;
  search?: string;
  locality?: string;
}): Promise<AdminWorkerRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const {
      data: { session },
    } = await supabase.auth.getSession();

    let records: AdminWorkerRecord[] | null = null;

    if (session?.access_token) {
      const res = await fetch('/api/admin/records?type=workers', {
        headers: { Authorization: `Bearer ${session.access_token}` },
        cache: 'no-store',
      });
      if (res.ok) {
        const json = (await res.json()) as { records?: AdminWorkerRecord[] };
        records = json.records || [];
      }
    }

    if (!records) {
      let query = supabase
        .from('worker_profiles')
        .select('*, profiles!user_id(full_name, phone), worker_skills(skills(name))');

      if (filters?.accountStatus && filters.accountStatus !== 'all') {
        query = query.eq('status', filters.accountStatus);
      }
      if (filters?.reviewStatus && filters.reviewStatus !== 'all') {
        query = query.eq('review_status', filters.reviewStatus);
      }

      const { data, error } = await query.order('created_at', { ascending: false });
      if (error) throw error;
      if (!data) return [];

      records = data.map((item) => {
        const skills = (item.worker_skills || [])
          .map((ws: { skills?: { name?: string } }) => ws.skills?.name)
          .filter(Boolean) as string[];
        const prof = item.profiles as { full_name?: string; phone?: string } | null;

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
    }

    return records.filter((w) => {
      if (filters?.accountStatus && filters.accountStatus !== 'all' && w.account_status !== filters.accountStatus) {
        return false;
      }
      if (filters?.reviewStatus && filters.reviewStatus !== 'all' && w.review_status !== filters.reviewStatus) {
        return false;
      }
      if (filters?.search) {
        const q = filters.search.toLowerCase();
        return (
          w.full_name.toLowerCase().includes(q) ||
          w.mobile_number.includes(q) ||
          w.locality.toLowerCase().includes(q)
        );
      }
      return true;
    });
  } catch (err) {
    console.error('[WorkerService] Fetch workers error:', err);
    return [];
  }
}

export async function fetchAdminWorkerDetail(id: string): Promise<AdminWorkerRecord | null> {
  const workers = await fetchAdminWorkers();
  return workers.find((w) => w.id === id) || null;
}

export async function reviewWorker(
  workerId: string,
  reviewStatus: 'reviewed' | 'needs_attention',
  expectedPath: string | null,
  notes?: string
): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_review_worker', {
      p_worker_id: workerId,
      p_review_status: reviewStatus,
      p_expected_path: expectedPath,
      p_notes: notes || null,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to update worker review status.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

export async function suspendWorker(
  workerId: string,
  reason: string
): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_suspend_worker', {
      p_worker_id: workerId,
      p_reason: reason,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to suspend worker.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

export async function reactivateWorker(workerId: string): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_reactivate_worker', {
      p_worker_id: workerId,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to reactivate worker.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

export async function getWorkerSelfieSignedUrl(storagePath: string): Promise<string | null> {
  if (!isSupabaseConfigured || !storagePath) {
    return null;
  }

  try {
    const { data, error } = await supabase.storage
      .from('worker-selfies')
      .createSignedUrl(storagePath, 300);
    if (error) throw error;
    return data?.signedUrl || null;
  } catch (err) {
    console.error('[WorkerService] Signed selfie URL error:', err);
    return null;
  }
}
