import { createClient, SupabaseClient, User } from '@supabase/supabase-js';

export type AdminAuthResult =
  | { ok: true; user: User; supabaseAdmin: SupabaseClient }
  | { ok: false; status: number; error: string };

/**
 * Verifies the incoming Bearer token against Supabase Auth and confirms the user
 * is an active administrator via public.admin_users or public.user_roles.
 */
export async function verifyAdminRequest(req: Request): Promise<AdminAuthResult> {
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL || '';
  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY || '';

  if (!supabaseUrl || !serviceRoleKey) {
    return { ok: false, status: 503, error: 'Server Supabase credentials are not configured.' };
  }

  const authHeader = req.headers.get('authorization') || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
  if (!token) {
    return { ok: false, status: 401, error: 'Authentication required. Please sign in.' };
  }

  const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: userData, error: userError } = await supabaseAdmin.auth.getUser(token);
  if (userError || !userData?.user) {
    return { ok: false, status: 401, error: 'Invalid or expired session. Please sign in again.' };
  }

  const user = userData.user;

  const { data: roleRow } = await supabaseAdmin
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id)
    .eq('role', 'admin')
    .maybeSingle();

  let isAdmin = Boolean(roleRow);

  if (!isAdmin) {
    const email = user.email || '';
    const { data: adminByUid } = await supabaseAdmin
      .from('admin_users')
      .select('id')
      .eq('user_id', user.id)
      .eq('is_active', true)
      .maybeSingle();

    if (adminByUid) {
      isAdmin = true;
    } else if (email && user.email_confirmed_at) {
      const { data: adminByEmail } = await supabaseAdmin
        .from('admin_users')
        .select('id')
        .is('user_id', null)
        .eq('email', email)
        .eq('is_active', true)
        .maybeSingle();
      isAdmin = Boolean(adminByEmail);
    }
  }

  if (!isAdmin) {
    return {
      ok: false,
      status: 403,
      error: 'Forbidden: This account is not listed in admin_users or user_roles (admin).',
    };
  }

  return { ok: true, user, supabaseAdmin };
}
