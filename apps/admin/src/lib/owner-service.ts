import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminOwnerBusinessSummary {
  id: string;
  name: string;
  business_type: string;
  verification_status: string;
  locality: string;
}

export interface AdminOwnerRecord {
  user_id: string;
  full_name: string;
  mobile_number: string;
  created_at: string;
  businesses_count: number;
  total_jobs_posted: number;
  businesses: AdminOwnerBusinessSummary[];
}

export async function fetchAdminOwners(filters?: { search?: string }): Promise<AdminOwnerRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const {
      data: { session },
    } = await supabase.auth.getSession();

    let results: AdminOwnerRecord[] | null = null;

    if (session?.access_token) {
      const res = await fetch('/api/admin/records?type=owners', {
        headers: { Authorization: `Bearer ${session.access_token}` },
        cache: 'no-store',
      });
      if (res.ok) {
        const json = (await res.json()) as { records?: AdminOwnerRecord[] };
        results = json.records || [];
      }
    }

    if (!results) {
      const { data: ownersData, error } = await supabase
        .from('user_roles')
        .select('user_id, profiles!user_id(full_name, phone, created_at)')
        .eq('role', 'owner');

      if (error) throw error;
      if (!ownersData || ownersData.length === 0) {
        return [];
      }

      results = [];
      for (const item of ownersData) {
        const uId = item.user_id;
        const profile = (
          item as unknown as { profiles: { full_name: string; phone: string; created_at: string } | null }
        ).profiles;

        const { data: bizData } = await supabase
          .from('businesses')
          .select('id, name, business_type, verification_status, locality')
          .eq('created_by', uId);

        const { count: jobsCount } = await supabase
          .from('jobs')
          .select('id', { count: 'exact', head: true })
          .eq('created_by', uId);

        results.push({
          user_id: uId,
          full_name: profile?.full_name || 'Owner',
          mobile_number: profile?.phone || '-',
          created_at: profile?.created_at || new Date().toISOString(),
          businesses_count: (bizData || []).length,
          total_jobs_posted: jobsCount || 0,
          businesses: (bizData || []) as AdminOwnerBusinessSummary[],
        });
      }
    }

    if (filters?.search) {
      const q = filters.search.toLowerCase();
      return results.filter(
        (o) =>
          o.full_name.toLowerCase().includes(q) ||
          o.mobile_number.includes(q) ||
          o.businesses.some((b) => b.name.toLowerCase().includes(q))
      );
    }

    return results;
  } catch (err) {
    console.error('[OwnerService] Error fetching owners:', err);
    return [];
  }
}

export async function fetchAdminOwnerDetail(userId: string): Promise<AdminOwnerRecord | null> {
  const owners = await fetchAdminOwners();
  return owners.find((o) => o.user_id === userId) || null;
}
