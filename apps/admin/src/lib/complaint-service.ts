import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminComplaintNote {
  id: string;
  admin_id: string;
  note: string;
  created_at: string;
}

export interface AdminComplaintRecord {
  id: string;
  submitted_by: string;
  submitted_by_name: string;
  reported_user_name?: string | null;
  business_name?: string | null;
  job_title?: string | null;
  category: 'worker_no_show' | 'owner_cancellation' | 'payment_dispute' | 'misbehaviour' | 'incorrect_job_info' | 'fake_profile' | 'other';
  description: string;
  evidence_path?: string | null;
  complaint_status: 'open' | 'under_review' | 'resolved' | 'dismissed';
  admin_notes?: string | null;
  submitted_at: string;
  resolved_at?: string | null;
  notes_history?: AdminComplaintNote[];
}

export async function fetchAdminComplaints(filters?: {
  status?: string;
  category?: string;
  search?: string;
}): Promise<AdminComplaintRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    let query = supabase
      .from('complaints')
      .select('*, profiles!submitted_by(full_name), businesses(name), jobs(title)');

    if (filters?.status && filters.status !== 'all') {
      query = query.eq('complaint_status', filters.status);
    }
    if (filters?.category && filters.category !== 'all') {
      query = query.eq('category', filters.category);
    }

    const { data, error } = await query.order('created_at', { ascending: false });
    if (error) throw error;
    if (!data) return [];

    const mapped = data.map((item) => ({
      id: item.id,
      submitted_by: item.submitted_by,
      submitted_by_name: item.profiles?.full_name || 'उपयोगकर्ता',
      reported_user_name: null,
      business_name: item.businesses?.name,
      job_title: item.jobs?.title,
      category: item.category,
      description: item.description,
      evidence_path: item.evidence_path,
      complaint_status: item.complaint_status,
      admin_notes: item.admin_notes,
      submitted_at: item.submitted_at || item.created_at,
      resolved_at: item.resolved_at,
    }));

    if (filters?.search) {
      const q = filters.search.toLowerCase();
      return mapped.filter(
        (c) =>
          c.description.toLowerCase().includes(q) ||
          c.submitted_by_name.toLowerCase().includes(q) ||
          (c.business_name && c.business_name.toLowerCase().includes(q))
      );
    }

    return mapped;
  } catch (err) {
    console.error('[ComplaintService] Fetch error:', err);
    return [];
  }
}

export async function fetchAdminComplaintDetail(id: string): Promise<AdminComplaintRecord | null> {
  const all = await fetchAdminComplaints();
  return all.find((c) => c.id === id) || null;
}

export async function resolveComplaint(
  complaintId: string,
  status: 'under_review' | 'resolved' | 'dismissed',
  notes?: string
): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_resolve_complaint', {
      p_complaint_id: complaintId,
      p_status: status,
      p_admin_notes: notes || null,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to update complaint.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

export async function addComplaintNote(
  complaintId: string,
  note: string
): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_add_complaint_note', {
      p_complaint_id: complaintId,
      p_note: note,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to add complaint note.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

export function formatComplaintCategory(cat: string): string {
  switch (cat) {
    case 'worker_no_show':
      return 'कार्यकर्ता अनुपस्थिति (No-Show)';
    case 'owner_cancellation':
      return 'आयोजक द्वारा अंतिम समय रद्दीकरण';
    case 'payment_dispute':
      return 'मानदेय / भुगतान विवाद';
    case 'misbehaviour':
      return 'अभद्र व्यवहार / अनुशासनहीनता';
    case 'incorrect_job_info':
      return 'गलत कार्य विवरण या स्थल';
    case 'fake_profile':
      return 'फर्जी प्रोफाइल / गलत पहचान';
    case 'other':
    default:
      return 'अन्य समस्या (Other)';
  }
}
