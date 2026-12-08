import { createBrowserClient } from '@supabase/ssr';
import type { SupabaseClient } from '@supabase/supabase-js';

const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL || '';
const supabasePublishableKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY || '';

export const isSupabaseConfigured = Boolean(
  supabaseUrl &&
  supabaseUrl !== 'https://your-project-id.supabase.co' &&
  supabasePublishableKey &&
  supabasePublishableKey !== 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.your_anon_key'
);

let _supabaseClient: SupabaseClient | null = null;

/**
 * Returns the shared browser Supabase client.
 * Safe for client-side queries protected by Row Level Security (RLS).
 */
export function getSupabaseClient(): SupabaseClient {
  if (!_supabaseClient) {
    if (!isSupabaseConfigured) {
      throw new Error('Supabase configuration is required.');
    }
    _supabaseClient = createBrowserClient(supabaseUrl, supabasePublishableKey);
  }
  return _supabaseClient;
}

export const supabase = getSupabaseClient();
