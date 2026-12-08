import { supabase, isSupabaseConfigured } from './supabase';

export interface AdminCategoryRecord {
  id: string;
  name: string;
  slug: string;
  description?: string | null;
  is_active: boolean;
  display_order: number;
  created_at: string;
  skills_count: number;
}

export async function fetchAdminCategories(): Promise<AdminCategoryRecord[]> {
  if (!isSupabaseConfigured) {
    return [];
  }

  try {
    const { data, error } = await supabase
      .from('categories')
      .select('*, skills(count)')
      .order('display_order', { ascending: true });

    if (error) throw error;
    if (!data) return [];

    return data.map((item) => ({
      id: item.id,
      name: item.name,
      slug: item.slug,
      description: item.description,
      is_active: item.is_active,
      display_order: item.display_order || 0,
      created_at: item.created_at,
      skills_count: item.skills?.[0]?.count || 0,
    }));
  } catch (err) {
    console.error('[CategoryService] Fetch error:', err);
    return [];
  }
}

export async function upsertCategory(params: {
  id?: string;
  name: string;
  slug: string;
  description?: string;
  isActive?: boolean;
  displayOrder?: number;
}): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_upsert_category', {
      p_id: params.id || null,
      p_name: params.name,
      p_slug: params.slug,
      p_description: params.description || null,
      p_is_active: params.isActive ?? true,
      p_display_order: params.displayOrder ?? 0,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to save category.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}

export async function toggleCategoryStatus(
  categoryId: string,
  isActive: boolean
): Promise<{ success: boolean; error?: string }> {
  if (!isSupabaseConfigured) {
    return { success: false, error: 'Supabase is not configured.' };
  }

  try {
    const { data, error } = await supabase.rpc('admin_toggle_category_status', {
      p_category_id: categoryId,
      p_is_active: isActive,
    });
    if (error) throw error;
    if (data?.success) return { success: true };
    return { success: false, error: 'Failed to update category status.' };
  } catch {
    return { success: false, error: 'Operation failed. Refresh and try again.' };
  }
}
