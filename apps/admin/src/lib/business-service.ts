import { supabase, isSupabaseConfigured } from './supabase';

export interface BusinessVerificationDocument {
  id: string;
  business_id: string;
  document_type: string;
  storage_path: string;
  file_name: string;
  file_size_bytes: number;
  mime_type: string;
  created_at: string;
}

export interface AdminBusinessRecord {
  id: string;
  name: string;
  business_type: string;
  description?: string | null;
  contact_person?: string | null;
  contact_phone: string;
  country: string;
  state: string;
  district: string;
  city: string;
  locality: string;
  address?: string | null;
  pincode: string;
  latitude?: number | null;
  longitude?: number | null;
  gst_or_trade_id?: string | null;
  verification_status: 'draft' | 'pending' | 'under_review' | 'verified' | 'rejected' | 'suspended';
  rejection_reason?: string | null;
  submitted_at?: string | null;
  reviewed_at?: string | null;
  reviewed_by?: string | null;
  verified_at?: string | null;
  is_first_job_approved: boolean;
  created_at: string;
  documents?: BusinessVerificationDocument[];
}

export interface AdminAuditLog {
  id: string;
  admin_id: string;
  action_type: string;
  entity_type: string;
  entity_id: string;
  details: Record<string, unknown>;
  created_at: string;
}

/**
 * Fetch all businesses with optional search & filters
 */
export async function fetchAdminBusinesses(filters?: {
  status?: string;
  category?: string;
  search?: string;
}): Promise<AdminBusinessRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const {
      data: { session },
    } = await supabase.auth.getSession();

    let records: AdminBusinessRecord[] | null = null;

    if (session?.access_token) {
      const res = await fetch('/api/admin/records?type=businesses', {
        headers: { Authorization: `Bearer ${session.access_token}` },
        cache: 'no-store',
      });
      if (res.ok) {
        const json = (await res.json()) as { records?: AdminBusinessRecord[] };
        records = json.records || [];
      }
    }

    if (!records) {
      const { data, error } = await supabase
        .from('businesses')
        .select('*, business_verification_documents(*)')
        .order('created_at', { ascending: false });

      if (error) throw error;
      if (!data) return [];

      records = data.map((item) => ({
        ...item,
        documents: item.business_verification_documents || [],
      })) as AdminBusinessRecord[];
    }

    return records.filter((b) => {
      if (filters?.status && filters.status !== 'all' && b.verification_status !== filters.status) {
        return false;
      }
      if (filters?.category && filters.category !== 'all' && b.business_type !== filters.category) {
        return false;
      }
      if (filters?.search) {
        const q = filters.search.toLowerCase();
        return (
          b.name.toLowerCase().includes(q) ||
          b.locality.toLowerCase().includes(q) ||
          (b.contact_person && b.contact_person.toLowerCase().includes(q))
        );
      }
      return true;
    });
  } catch (err) {
    console.error('[BusinessService] Error querying businesses:', err);
    return [];
  }
}

/**
 * Fetch single business details with documents & audit history
 */
export async function fetchAdminBusinessDetail(id: string): Promise<{
  business: AdminBusinessRecord | null;
  auditLogs: AdminAuditLog[];
}> {
  if (!isSupabaseConfigured) {
    return { business: null, auditLogs: [] };
  }

  try {
    const { data: biz, error: bizError } = await supabase
      .from('businesses')
      .select('*, business_verification_documents(*)')
      .eq('id', id)
      .single();

    if (bizError) throw bizError;

    const { data: logs } = await supabase
      .from('admin_audit_logs')
      .select('*')
      .eq('entity_type', 'business')
      .eq('entity_id', id)
      .order('created_at', { ascending: false });

    return {
      business: {
        ...biz,
        documents: biz.business_verification_documents || [],
      } as AdminBusinessRecord,
      auditLogs: (logs || []) as AdminAuditLog[],
    };
  } catch (err) {
    console.error('[BusinessService] Detail fetch error:', err);
    return { business: null, auditLogs: [] };
  }
}

/**
 * Perform Admin Review Action via secure database RPC
 */
export async function performAdminBusinessReview(params: {
  businessId: string;
  action: 'approve' | 'reject' | 'mark_under_review' | 'suspend' | 'reactivate';
  rejectionReason?: string;
}): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_review_business', {
      p_business_id: params.businessId,
      p_action: params.action,
      p_rejection_reason: params.rejectionReason || null,
    });

    if (error) throw error;
    if (data && data.success) {
      return { success: true };
    }
    return { success: false, error: 'RPC failed' };
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    console.error('[BusinessService] Review action error:', message);
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

/**
 * Generate a temporary signed download URL for private business documents
 */
export async function getDocumentSignedUrl(storagePath: string): Promise<string | null> {
  if (!isSupabaseConfigured || !storagePath) {
    return null;
  }

  try {
    const { data, error } = await supabase.storage
      .from('business-documents')
      .createSignedUrl(storagePath, 3600); // 1 hour validity

    if (error) throw error;
    return data?.signedUrl || null;
  } catch (err) {
    console.error('[BusinessService] Signed URL error:', err);
    return null;
  }
}

export function formatCategoryName(categoryType: string): string {
  switch (categoryType) {
    case 'marriage_hall':
      return 'मैरिज लॉन / हॉल (Marriage Hall)';
    case 'catering_agency':
      return 'कैटरिंग एजेंसी (Catering Agency)';
    case 'tent_house':
      return 'टेंट हाउस (Tent House)';
    case 'event_organizer':
      return 'इवेंट ऑर्गनाइज़र (Event Organizer)';
    case 'dj_sound':
      return 'डीजे व साउंड (DJ & Sound)';
    case 'other':
    default:
      return 'अन्य व्यापार (Other)';
  }
}
