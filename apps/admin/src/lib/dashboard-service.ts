import { supabase, isSupabaseConfigured } from './supabase';

export interface DashboardMetrics {
  users: {
    total_workers: number;
    active_workers: number;
    suspended_workers: number;
    unreviewed_workers: number;
    total_owners: number;
    total_businesses: number;
    verified_businesses: number;
    pending_business_verifications: number;
  };
  jobs: {
    total_jobs: number;
    draft_jobs: number;
    pending_approval_jobs: number;
    published_jobs: number;
    completed_jobs: number;
    cancelled_jobs: number;
    expired_jobs: number;
  };
  bookings: {
    total_bookings: number;
    confirmed_bookings: number;
    checked_in_bookings: number;
    completed_bookings: number;
    cancelled_bookings: number;
  };
  attendance: {
    total_records: number;
    present: number;
    absent: number;
    no_show: number;
  };
  complaints: {
    total_complaints: number;
    open: number;
    under_review: number;
    resolved: number;
    dismissed: number;
  };
}

export type DashboardMetricsStatus = 'ok' | 'unauthenticated' | 'forbidden' | 'error';

export interface DashboardMetricsResult {
  metrics: DashboardMetrics | null;
  status: DashboardMetricsStatus;
  errorMessage?: string;
}

/**
 * Client-side authenticated fetcher for live dashboard metrics.
 * Uses the active browser Supabase session to query /api/admin/metrics
 * (with fallback to the get_admin_dashboard_metrics RPC).
 */
export async function fetchDashboardMetricsClient(): Promise<DashboardMetricsResult> {
  if (!isSupabaseConfigured) {
    return { metrics: null, status: 'error', errorMessage: 'Supabase is not configured.' };
  }

  try {
    const {
      data: { session },
    } = await supabase.auth.getSession();

    if (!session?.access_token) {
      return {
        metrics: null,
        status: 'unauthenticated',
        errorMessage: 'Sign in at /login with an authorized Admin account to view live data.',
      };
    }

    const res = await fetch('/api/admin/metrics', {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${session.access_token}`,
      },
      cache: 'no-store',
    });

    if (res.ok) {
      const json = (await res.json()) as { metrics?: DashboardMetrics };
      if (json.metrics) {
        return { metrics: json.metrics, status: 'ok' };
      }
    }

    if (res.status === 401) {
      return {
        metrics: null,
        status: 'unauthenticated',
        errorMessage: 'Your admin session expired. Please sign in again.',
      };
    }

    if (res.status === 403) {
      const errJson = (await res.json().catch(() => ({}))) as { error?: string };
      return {
        metrics: null,
        status: 'forbidden',
        errorMessage:
          errJson.error ||
          'This signed-in account is not authorized in admin_users or user_roles (admin).',
      };
    }

    // Fallback to direct RPC if route handler isn't available
    const { data, error } = await supabase.rpc('get_admin_dashboard_metrics');
    if (error) {
      return { metrics: null, status: 'error', errorMessage: 'Metrics unavailable.' };
    }
    if (data) {
      return { metrics: data as DashboardMetrics, status: 'ok' };
    }

    return { metrics: null, status: 'error', errorMessage: 'No metrics returned.' };
  } catch {
    return { metrics: null, status: 'error', errorMessage: 'Metrics unavailable.' };
  }
}

export async function fetchDashboardMetrics(): Promise<DashboardMetrics | null> {
  if (!isSupabaseConfigured) {
    return null;
  }

  try {
    const { data, error } = await supabase.rpc('get_admin_dashboard_metrics');
    if (error) throw error;
    if (data) {
      return data as DashboardMetrics;
    }
  } catch (err) {
    console.error('[DashboardService] Error fetching metrics RPC:', err);
  }

  return null;
}
