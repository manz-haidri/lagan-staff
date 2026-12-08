import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminJobSkill {
  id: string;
  name: string;
}

export interface AdminJobRecord {
  id: string;
  business_id: string;
  business_name: string;
  business_category: string;
  business_verification_status: string;
  contact_person?: string | null;
  contact_phone: string;
  category_id: string;
  category_name: string;
  title: string;
  description?: string | null;
  venue_name?: string | null;
  reporting_address: string;
  locality: string;
  city: string;
  pincode: string;
  latitude?: number | null;
  longitude?: number | null;
  shift_date: string;
  start_time: string;
  end_time: string;
  is_overnight: boolean;
  workers_needed: number;
  workers_confirmed: number;
  wage_amount: number;
  wage_rate_unit: string;
  payment_instructions?: string | null;
  food_provided: boolean;
  food_details?: string | null;
  transport_provided: boolean;
  transport_details?: string | null;
  special_instructions?: string | null;
  is_first_job: boolean;
  status: 'draft' | 'pending_admin_approval' | 'published' | 'filled' | 'in_progress' | 'completed' | 'cancelled' | 'rejected';
  admin_rejection_reason?: string | null;
  approved_by?: string | null;
  approved_at?: string | null;
  published_at?: string | null;
  created_at: string;
  skills: AdminJobSkill[];
}

/**
 * Fetch pending first-job submissions for Admin Approval Queue
 */
export async function fetchJobApprovalsQueue(): Promise<AdminJobRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const { data, error } = await supabase
      .from('jobs')
      .select(`
        *,
        categories(name),
        businesses(name, business_type, contact_person, contact_phone, locality, address, verification_status),
        job_skills(skills(id, name))
      `)
      .eq('status', 'pending_admin_approval')
      .order('created_at', { ascending: true });

    if (error || !data) {
      if (error) console.warn('[Admin] fetchJobApprovalsQueue error:', error.message);
      return [];
    }

    return data.map(formatDbJobRecord);
  } catch (err) {
    console.warn('[Admin] fetchJobApprovalsQueue error:', err);
    return [];
  }
}

/**
 * Fetch detailed job record by ID
 */
export async function fetchJobDetail(jobId: string): Promise<AdminJobRecord | null> {
  if (!isSupabaseConfigured) {
    return null;
  }

  try {
    const { data, error } = await supabase
      .from('jobs')
      .select(`
        *,
        categories(name),
        businesses(name, business_type, contact_person, contact_phone, locality, address, verification_status),
        job_skills(skills(id, name))
      `)
      .eq('id', jobId)
      .single();

    if (error || !data) {
      return null;
    }

    return formatDbJobRecord(data);
  } catch (err) {
    console.warn('[Admin] fetchJobDetail error:', err);
    return null;
  }
}

/**
 * Execute atomic Admin review for First-Job approval / rejection
 */
export async function adminReviewFirstJob(params: {
  jobId: string;
  action: 'approve' | 'reject';
  rejectionReason?: string;
  internalNotes?: string;
}): Promise<{ success: boolean; message: string }> {
  if (!isSupabaseConfigured) {
    throw new Error('Supabase is not configured.');
  }

  try {
    const { data, error } = await supabase.rpc('admin_review_first_job', {
      p_job_id: params.jobId,
      p_action: params.action,
      p_rejection_reason: params.rejectionReason || null,
      p_internal_notes: params.internalNotes || null,
    });

    if (error) {
      throw new Error(error.message);
    }

    return {
      success: true,
      message: (data as { message?: string })?.message || 'समीक्षा निर्णय सफलतापूर्वक दर्ज हुआ।',
    };
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    throw new Error(`व्यवस्थापक समीक्षा विफल: ${message}`);
  }
}

/**
 * Fetch Master Jobs Directory with filters and search
 */
export async function fetchMasterJobsList(params?: {
  search?: string;
  status?: string;
  category?: string;
  page?: number;
  limit?: number;
}): Promise<{ jobs: AdminJobRecord[]; total: number }> {
  if (!isSupabaseConfigured) {
    return { jobs: [], total: 0 };
  }

  try {
    let query = supabase.from('jobs').select(
      `
        *,
        categories(name),
        businesses(name, business_type, contact_person, contact_phone, locality, address, verification_status),
        job_skills(skills(id, name))
      `,
      { count: 'exact' }
    );

    if (params?.status && params.status !== 'all') {
      query = query.eq('status', params.status);
    }
    if (params?.category && params.category !== 'all') {
      query = query.eq('category_id', params.category);
    }
    if (params?.search) {
      const term = params.search.trim();
      if (!/^[\p{L}\p{M}\p{N} '-]{1,80}$/u.test(term)) return { jobs: [], total: 0 };
      query = query.or(`title.ilike.%${term}%,locality.ilike.%${term}%,venue_name.ilike.%${term}%`);
    }

    const page = params?.page || 1;
    const limit = params?.limit || 20;
    const from = (page - 1) * limit;
    const to = from + limit - 1;

    const { data, error, count } = await query
      .order('created_at', { ascending: false })
      .range(from, to);

    if (error || !data) {
      return { jobs: [], total: 0 };
    }

    return {
      jobs: data.map(formatDbJobRecord),
      total: count || data.length,
    };
  } catch (err) {
    console.warn('[Admin] fetchMasterJobsList error:', err);
    return { jobs: [], total: 0 };
  }
}

// Helper to format raw database record into AdminJobRecord
function formatDbJobRecord(row: Record<string, unknown>): AdminJobRecord {
  const biz = (row.businesses as Record<string, unknown>) || {};
  const cat = (row.categories as Record<string, unknown>) || {};
  const jobSkills = (row.job_skills as Array<Record<string, unknown>>) || [];

  const parsedSkills: AdminJobSkill[] = [];
  for (const js of jobSkills) {
    if (js.skills && typeof js.skills === 'object') {
      const s = js.skills as Record<string, unknown>;
      parsedSkills.push({
        id: String(s.id || ''),
        name: String(s.name || ''),
      });
    }
  }

  return {
    id: String(row.id || ''),
    business_id: String(row.business_id || ''),
    business_name: String(biz.name || row.business_name || 'व्यापार प्रतिष्ठान'),
    business_category: String(biz.business_type || 'other'),
    business_verification_status: String(biz.verification_status || 'verified'),
    contact_person: (biz.contact_person as string) || null,
    contact_phone: String(biz.contact_phone || '+91 98765 00000'),
    category_id: String(row.category_id || ''),
    category_name: String(cat.name || 'इवेंट कार्य'),
    title: String(row.title || ''),
    description: (row.description as string) || null,
    venue_name: (row.venue_name as string) || null,
    reporting_address: String(row.reporting_address || ''),
    locality: String(row.locality || 'Ghazipur'),
    city: String(row.city || 'Ghazipur'),
    pincode: String(row.pincode || '233001'),
    latitude: typeof row.latitude === 'number' ? row.latitude : null,
    longitude: typeof row.longitude === 'number' ? row.longitude : null,
    shift_date: String(row.shift_date || ''),
    start_time: String(row.start_time || ''),
    end_time: String(row.end_time || ''),
    is_overnight: Boolean(row.is_overnight),
    workers_needed: Number(row.workers_needed || 1),
    workers_confirmed: Number(row.workers_confirmed || 0),
    wage_amount: Number(row.wage_amount || 500),
    wage_rate_unit: String(row.wage_rate_unit || 'per_shift'),
    payment_instructions: (row.payment_instructions as string) || null,
    food_provided: Boolean(row.food_provided),
    food_details: (row.food_details as string) || null,
    transport_provided: Boolean(row.transport_provided),
    transport_details: (row.transport_details as string) || null,
    special_instructions: (row.special_instructions as string) || null,
    is_first_job: Boolean(row.is_first_job),
    status: (row.status as AdminJobRecord['status']) || 'draft',
    admin_rejection_reason: (row.admin_rejection_reason as string) || null,
    approved_by: (row.approved_by as string) || null,
    approved_at: (row.approved_at as string) || null,
    published_at: (row.published_at as string) || null,
    created_at: String(row.created_at || new Date().toISOString()),
    skills: parsedSkills,
  };
}

/**
 * Administrative Emergency Cancellation of a Job
 */
export async function adminCancelJob(params: {
  jobId: string;
  reason: string;
}): Promise<{ success: boolean; message: string }> {
  if (!isSupabaseConfigured) {
    throw new Error('Supabase is not configured.');
  }

  try {
    const { data, error } = await supabase.rpc('admin_cancel_job', {
      p_job_id: params.jobId,
      p_reason: params.reason,
    });

    if (error) {
      throw new Error(error.message);
    }

    return {
      success: true,
      message: (data as { message?: string })?.message || 'कार्य सफलतापूर्वक निरस्त किया गया।',
    };
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    throw new Error(`कार्य निरस्तीकरण विफल: ${message}`);
  }
}

