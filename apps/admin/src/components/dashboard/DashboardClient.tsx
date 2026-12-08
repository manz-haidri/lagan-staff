'use client';

import React, { useCallback, useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import {
  Users,
  Building2,
  Briefcase,
  CalendarCheck,
  AlertOctagon,
  ArrowUpRight,
  Clock,
  UserCheck,
  FileCheck2,
  Calendar,
  Sparkles,
  CheckCircle2,
  Layers,
  BarChart3,
  TrendingUp,
  RefreshCw,
  Lock,
  ShieldAlert,
} from 'lucide-react';
import {
  fetchDashboardMetricsClient,
  type DashboardMetrics,
  type DashboardMetricsStatus,
} from '@/lib/dashboard-service';

interface DashboardClientProps {
  initialMetrics?: DashboardMetrics | null;
}

function CountUpNumber({ value, duration = 650 }: { value: number; duration?: number }) {
  const [display, setDisplay] = useState(0);

  useEffect(() => {
    const reducedMotion =
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    let frame = 0;
    const start = performance.now();

    const tick = (now: number) => {
      if (reducedMotion) {
        setDisplay(value);
        return;
      }
      const progress = Math.min((now - start) / duration, 1);
      const eased = 1 - Math.pow(1 - progress, 3);
      setDisplay(Math.round(value * eased));
      if (progress < 1) {
        frame = requestAnimationFrame(tick);
      }
    };

    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [value, duration]);

  return <>{display.toLocaleString('en-IN')}</>;
}

export function DashboardClient({ initialMetrics = null }: DashboardClientProps) {
  const [m, setM] = useState<DashboardMetrics | null>(initialMetrics);
  const [status, setStatus] = useState<DashboardMetricsStatus>(initialMetrics ? 'ok' : 'error');
  const [errorMessage, setErrorMessage] = useState<string | undefined>(undefined);
  const [loading, setLoading] = useState(!initialMetrics);
  const [refreshing, setRefreshing] = useState(false);
  const [lastSyncedAt, setLastSyncedAt] = useState<string | null>(null);

  const [pipelineTab, setPipelineTab] = useState<'operations' | 'attendance'>('operations');
  const [donutMode, setDonutMode] = useState<'attendance' | 'bookings'>('attendance');
  const [activeSlice, setActiveSlice] = useState<string | null>(null);

  const loadMetrics = useCallback(async (isManual = false) => {
    if (isManual) setRefreshing(true);
    const res = await fetchDashboardMetricsClient();
    if (res.metrics) {
      setM(res.metrics);
      setStatus('ok');
      setErrorMessage(undefined);
      setLastSyncedAt(
        new Intl.DateTimeFormat('en-IN', {
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
        }).format(new Date())
      );
    } else {
      setStatus(res.status);
      setErrorMessage(res.errorMessage);
    }
    setLoading(false);
    setRefreshing(false);
  }, []);

  // Auto-fetch on mount + auto-refresh every 20s + refetch when window regains focus
  useEffect(() => {
    let active = true;

    const run = async () => {
      const res = await fetchDashboardMetricsClient();
      if (!active) return;
      if (res.metrics) {
        setM(res.metrics);
        setStatus('ok');
        setErrorMessage(undefined);
        setLastSyncedAt(
          new Intl.DateTimeFormat('en-IN', {
            hour: '2-digit',
            minute: '2-digit',
            second: '2-digit',
          }).format(new Date())
        );
      } else {
        setStatus(res.status);
        setErrorMessage(res.errorMessage);
      }
      setLoading(false);
    };

    run();

    const interval = window.setInterval(() => {
      if (document.visibilityState === 'visible') {
        void loadMetrics(false);
      }
    }, 20000);

    const handleFocus = () => {
      void loadMetrics(false);
    };
    window.addEventListener('focus', handleFocus);

    return () => {
      active = false;
      window.clearInterval(interval);
      window.removeEventListener('focus', handleFocus);
    };
  }, [loadMetrics]);

  const todayFormatted = useMemo(() => {
    return new Intl.DateTimeFormat('en-US', {
      weekday: 'long',
      month: 'short',
      day: 'numeric',
      year: 'numeric',
    }).format(new Date());
  }, []);

  if (loading) {
    return (
      <div className="space-y-6 animate-fade-up">
        <div className="flex items-center justify-between">
          <div>
            <h1 className="text-2xl font-black tracking-tight text-[#1F1F1F]">Dashboard</h1>
            <p className="text-xs font-medium text-[#736D65]">
              Fetching live Ghazipur marketplace data...
            </p>
          </div>
        </div>
        <div className="hero-banner-surface rounded-3xl p-8 text-white/80">
          <div className="flex items-center gap-3 text-xs font-semibold">
            <RefreshCw className="h-4 w-4 animate-spin text-[#F37021]" />
            <span>Syncing live workers, businesses, jobs, and bookings from Supabase...</span>
          </div>
        </div>
      </div>
    );
  }

  if (!m) {
    const isAuthIssue = status === 'unauthenticated' || status === 'forbidden';
    return (
      <div className="space-y-6 animate-fade-up">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h1 className="text-2xl font-black tracking-tight text-[#1F1F1F]">Dashboard</h1>
            <p className="text-xs font-medium text-[#736D65]">
              LaganStaff Ghazipur marketplace command overview
            </p>
          </div>
          <button
            type="button"
            onClick={() => void loadMetrics(true)}
            disabled={refreshing}
            className="inline-flex w-fit items-center gap-1.5 rounded-full border border-[#E2DAD0] bg-white px-4 py-2 text-xs font-semibold text-[#1F1F1F] hover:border-[#F37021]/45 btn-tactile"
          >
            <RefreshCw className={`h-3.5 w-3.5 text-[#F37021] ${refreshing ? 'animate-spin' : ''}`} />
            <span>Retry Sync</span>
          </button>
        </div>

        <div
          role="status"
          className="rounded-3xl border border-[#EAE5DC] bg-white p-8 text-center shadow-xs"
        >
          <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-[#FFF1E4] text-[#F37021]">
            {status === 'forbidden' ? <ShieldAlert className="h-6 w-6" /> : <Lock className="h-6 w-6" />}
          </div>
          <p className="mt-4 text-base font-bold text-[#1F1F1F]">
            {status === 'unauthenticated'
              ? 'Admin Sign-In Required'
              : status === 'forbidden'
                ? 'Account Missing Admin Permission'
                : 'Dashboard data is unavailable'}
          </p>
          <p className="mx-auto mt-1.5 max-w-md text-xs leading-relaxed text-[#736D65]">
            {errorMessage ||
              'Sign in with an authorized admin account listed in public.admin_users or public.user_roles to view live mobile app registrations.'}
          </p>
          {isAuthIssue && (
            <div className="mt-5 flex justify-center gap-2.5">
              <Link
                href="/login"
                className="inline-flex items-center gap-2 rounded-full bg-[#232323] px-5 py-2.5 text-xs font-semibold text-white shadow-sm hover:bg-[#343434] btn-tactile"
              >
                <Lock className="h-3.5 w-3.5 text-[#F37021]" />
                <span>Go to Admin Login</span>
              </Link>
            </div>
          )}
        </div>
      </div>
    );
  }

  // Pipeline rows for "Marketplace Funnel"
  const operationsRows = [
    {
      label: 'Active Workers',
      count: m.users.active_workers,
      total: Math.max(m.users.total_workers, 1),
      color: 'bg-gradient-to-r from-[#F37021] to-[#FF8A3D]',
      textColor: 'text-white',
      badge: `${m.users.total_workers} total`,
      positive: true,
    },
    {
      label: 'Verified Businesses',
      count: m.users.verified_businesses,
      total: Math.max(m.users.total_businesses, 1),
      color: 'bg-[#262626]',
      textColor: 'text-white',
      badge: `${m.users.pending_business_verifications} pending`,
      positive: m.users.pending_business_verifications === 0,
    },
    {
      label: 'Published Jobs',
      count: m.jobs.published_jobs,
      total: Math.max(m.jobs.total_jobs, 1),
      color: 'bg-[#3A3734]',
      textColor: 'text-white',
      badge: `${m.jobs.pending_approval_jobs} in review`,
      positive: m.jobs.pending_approval_jobs === 0,
    },
    {
      label: 'Completed Shifts',
      count: m.bookings.completed_bookings,
      total: Math.max(m.bookings.total_bookings, 1),
      color: 'bg-[#8C857B]',
      textColor: 'text-white',
      badge: `${m.bookings.confirmed_bookings} confirmed`,
      positive: true,
    },
  ];

  const attendanceRows = [
    {
      label: 'Present Shifts',
      count: m.attendance.present,
      total: Math.max(m.attendance.total_records, 1),
      color: 'bg-gradient-to-r from-[#F37021] to-[#FF8A3D]',
      textColor: 'text-white',
      badge: 'Verified gate PIN',
      positive: true,
    },
    {
      label: 'Checked In',
      count: m.bookings.checked_in_bookings,
      total: Math.max(m.bookings.total_bookings, 1),
      color: 'bg-[#262626]',
      textColor: 'text-white',
      badge: 'On-site active',
      positive: true,
    },
    {
      label: 'Absent',
      count: m.attendance.absent,
      total: Math.max(m.attendance.total_records, 1),
      color: 'bg-[#4E4A45]',
      textColor: 'text-white',
      badge: 'Unfulfilled',
      positive: m.attendance.absent === 0,
    },
    {
      label: 'No-Show',
      count: m.attendance.no_show,
      total: Math.max(m.attendance.total_records, 1),
      color: 'bg-[#9A9287]',
      textColor: 'text-white',
      badge: 'Flagged',
      positive: m.attendance.no_show === 0,
    },
  ];

  const funnelRows = pipelineTab === 'operations' ? operationsRows : attendanceRows;

  // Donut Chart slices
  const donutSlices =
    donutMode === 'attendance'
      ? [
          { id: 'present', label: 'Present', value: m.attendance.present, color: '#F37021' },
          {
            id: 'confirmed',
            label: 'Confirmed',
            value: m.bookings.confirmed_bookings,
            color: '#232323',
          },
          { id: 'absent', label: 'Absent', value: m.attendance.absent, color: '#8C857B' },
          { id: 'no_show', label: 'No-Show', value: m.attendance.no_show, color: '#DDD5C9' },
        ]
      : [
          {
            id: 'completed',
            label: 'Completed',
            value: m.bookings.completed_bookings,
            color: '#F37021',
          },
          {
            id: 'confirmed',
            label: 'Confirmed',
            value: m.bookings.confirmed_bookings,
            color: '#232323',
          },
          {
            id: 'checked_in',
            label: 'Checked In',
            value: m.bookings.checked_in_bookings,
            color: '#8C857B',
          },
          {
            id: 'cancelled',
            label: 'Cancelled',
            value: m.bookings.cancelled_bookings,
            color: '#DDD5C9',
          },
        ];

  const donutTotal = donutSlices.reduce((acc, s) => acc + s.value, 0);
  const attendanceRate =
    m.attendance.total_records > 0
      ? Math.round((m.attendance.present / m.attendance.total_records) * 100)
      : 0;

  // SVG Donut geometry
  const radius = 52;
  const circumference = 2 * Math.PI * radius;
  const donutSegments = donutSlices.reduce<
    Array<(typeof donutSlices)[number] & { pct: number; length: number; offset: number }>
  >((acc, slice) => {
    const prevOffset = acc.length > 0 ? acc[acc.length - 1].offset + acc[acc.length - 1].length : 0;
    const pct = donutTotal > 0 ? slice.value / donutTotal : 0;
    const length = pct * circumference;
    acc.push({
      ...slice,
      pct,
      length,
      offset: prevOffset,
    });
    return acc;
  }, []);

  // Platform Readiness / Health Score (0-100) for segmented dot meter
  const pendingBacklog =
    m.users.pending_business_verifications +
    m.jobs.pending_approval_jobs +
    m.users.unreviewed_workers +
    m.complaints.open +
    m.complaints.under_review;

  const totalBase =
    m.users.total_businesses + m.jobs.total_jobs + m.users.total_workers + m.complaints.total_complaints;
  const healthScore =
    totalBase > 0
      ? Math.max(15, Math.min(100, Math.round(100 - (pendingBacklog / Math.max(totalBase, 1)) * 100)))
      : 92;
  const totalDots = 18;
  const filledDots = Math.round((healthScore / 100) * totalDots);

  const openComplaintsCount = m.complaints.open + m.complaints.under_review;

  return (
    <div className="space-y-6">
      {/* Header Row */}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between animate-fade-up">
        <div>
          <h1 className="text-2xl font-black tracking-tight text-[#1F1F1F]">Dashboard</h1>
          <p className="text-xs font-medium text-[#736D65]">
            Ghazipur marketplace operations, queues & live moderation pulse.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <button
            type="button"
            onClick={() => void loadMetrics(true)}
            disabled={refreshing}
            title="Auto-fetches every 20s and on window focus. Click to refresh now."
            className="inline-flex items-center gap-1.5 rounded-full border border-[#E2DAD0] bg-white px-3.5 py-2 text-xs font-semibold text-[#5A554E] shadow-xs hover:border-[#F37021]/45 hover:text-[#1F1F1F] btn-tactile"
          >
            <span className="h-2 w-2 rounded-full bg-emerald-500" />
            <RefreshCw className={`h-3.5 w-3.5 text-[#F37021] ${refreshing ? 'animate-spin' : ''}`} />
            <span>{lastSyncedAt ? `Live • ${lastSyncedAt}` : 'Live Sync'}</span>
          </button>

          <Link
            href="/admin/business-verifications"
            className="inline-flex items-center gap-2 rounded-full border border-[#E2DAD0] bg-white px-4 py-2 text-xs font-semibold text-[#1F1F1F] shadow-xs hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
          >
            <Building2 className="h-3.5 w-3.5 text-[#F37021]" />
            <span>Verify Businesses</span>
            <span className="rounded-full bg-[#F4F0EA] px-2 py-0.5 text-[11px] font-bold text-[#1F1F1F]">
              {m.users.pending_business_verifications}
            </span>
          </Link>

          <Link
            href="/admin/job-approvals"
            className="inline-flex items-center gap-2 rounded-full bg-[#F37021] px-4 py-2 text-xs font-semibold text-white shadow-[0_6px_18px_rgba(243,112,33,0.28)] hover:bg-[#E05E12] btn-tactile"
          >
            <Clock className="h-3.5 w-3.5" />
            <span>Review First Jobs</span>
            <span className="rounded-full bg-white/20 px-2 py-0.5 text-[11px] font-bold text-white">
              {m.jobs.pending_approval_jobs}
            </span>
          </Link>
        </div>
      </div>

      {/* Dark Hero Banner with Glassmorphic KPI Cards */}
      <section
        className="hero-banner-surface relative overflow-hidden rounded-3xl p-5 sm:p-6 text-white shadow-[0_18px_40px_rgba(24,20,16,0.14)] animate-fade-up"
        style={{ animationDelay: '40ms' }}
      >
        {/* Subtle decorative grid lines */}
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 opacity-[0.07]"
          style={{
            backgroundImage:
              'linear-gradient(to right, #ffffff 1px, transparent 1px), linear-gradient(to bottom, #ffffff 1px, transparent 1px)',
            backgroundSize: '42px 42px',
          }}
        />

        <div className="relative z-10 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="text-xl sm:text-2xl font-bold tracking-tight text-white">
              Welcome back, Administrator!
            </h2>
            <p className="mt-0.5 text-xs text-white/70 font-medium">
              Here&apos;s your LaganStaff marketplace summary for today.
            </p>
          </div>

          <div className="inline-flex w-fit items-center gap-2 rounded-full bg-white px-3.5 py-1.5 text-xs font-semibold text-[#1F1F1F] shadow-sm">
            <Calendar className="h-3.5 w-3.5 text-[#F37021]" />
            <span>{todayFormatted}</span>
          </div>
        </div>

        {/* 4 Translucent Glassmorphic Stat Tiles */}
        <div className="relative z-10 mt-6 grid grid-cols-1 gap-3.5 sm:grid-cols-2 lg:grid-cols-4">
          {/* Workers */}
          <Link
            href="/admin/workers"
            className="group rounded-2xl border border-white/15 bg-white/10 p-4 backdrop-blur-md hover:border-[#F37021]/60 hover:bg-white/15 btn-tactile"
          >
            <div className="flex items-start gap-3">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-white text-[#1F1F1F] shadow-xs transition-transform duration-200 group-hover:scale-105">
                <Users className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <div className="text-xs font-semibold text-white/90">Total Workers</div>
                <div className="mt-0.5 flex items-center gap-1 text-[11px] font-semibold text-emerald-400">
                  <TrendingUp className="h-3 w-3" />
                  <span>{m.users.active_workers} active</span>
                </div>
              </div>
            </div>
            <div className="mt-4 flex items-end justify-between">
              <div className="text-3xl font-black tracking-tight text-white">
                <CountUpNumber value={m.users.total_workers} />
              </div>
              <span className="text-[11px] font-medium text-white/65">
                {m.users.unreviewed_workers} unreviewed
              </span>
            </div>
          </Link>

          {/* Businesses */}
          <Link
            href="/admin/businesses"
            className="group rounded-2xl border border-white/15 bg-white/10 p-4 backdrop-blur-md hover:border-[#F37021]/60 hover:bg-white/15 btn-tactile"
          >
            <div className="flex items-start gap-3">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-white text-[#1F1F1F] shadow-xs transition-transform duration-200 group-hover:scale-105">
                <Building2 className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <div className="text-xs font-semibold text-white/90">Businesses</div>
                <div className="mt-0.5 flex items-center gap-1 text-[11px] font-semibold text-emerald-400">
                  <CheckCircle2 className="h-3 w-3" />
                  <span>{m.users.verified_businesses} verified</span>
                </div>
              </div>
            </div>
            <div className="mt-4 flex items-end justify-between">
              <div className="text-3xl font-black tracking-tight text-white">
                <CountUpNumber value={m.users.total_businesses} />
              </div>
              <span className="text-[11px] font-medium text-amber-300">
                {m.users.pending_business_verifications} pending KYC
              </span>
            </div>
          </Link>

          {/* Jobs */}
          <Link
            href="/admin/jobs"
            className="group rounded-2xl border border-white/15 bg-white/10 p-4 backdrop-blur-md hover:border-[#F37021]/60 hover:bg-white/15 btn-tactile"
          >
            <div className="flex items-start gap-3">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-white text-[#1F1F1F] shadow-xs transition-transform duration-200 group-hover:scale-105">
                <Briefcase className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <div className="text-xs font-semibold text-white/90">Jobs Posted</div>
                <div className="mt-0.5 flex items-center gap-1 text-[11px] font-semibold text-[#FF9D5C]">
                  <span>{m.jobs.published_jobs} live shifts</span>
                </div>
              </div>
            </div>
            <div className="mt-4 flex items-end justify-between">
              <div className="text-3xl font-black tracking-tight text-white">
                <CountUpNumber value={m.jobs.total_jobs} />
              </div>
              <span className="text-[11px] font-medium text-white/65">
                {m.jobs.pending_approval_jobs} in review
              </span>
            </div>
          </Link>

          {/* Shift Bookings */}
          <Link
            href="/admin/bookings"
            className="group rounded-2xl border border-white/15 bg-white/10 p-4 backdrop-blur-md hover:border-[#F37021]/60 hover:bg-white/15 btn-tactile"
          >
            <div className="flex items-start gap-3">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-white text-[#1F1F1F] shadow-xs transition-transform duration-200 group-hover:scale-105">
                <CalendarCheck className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <div className="text-xs font-semibold text-white/90">Shift Bookings</div>
                <div className="mt-0.5 flex items-center gap-1 text-[11px] font-semibold text-emerald-400">
                  <span>{m.attendance.present} present</span>
                </div>
              </div>
            </div>
            <div className="mt-4 flex items-end justify-between">
              <div className="text-3xl font-black tracking-tight text-white">
                <CountUpNumber value={m.bookings.total_bookings} />
              </div>
              <span className="text-[11px] font-medium text-rose-300">
                {m.attendance.no_show} no-show
              </span>
            </div>
          </Link>
        </div>
      </section>

      {/* Middle Analytics Row: Conversion Funnel + Donut Breakdown */}
      <div
        className="grid grid-cols-1 gap-5 lg:grid-cols-12 animate-fade-up"
        style={{ animationDelay: '90ms' }}
      >
        {/* Pipeline Funnel */}
        <div className="lg:col-span-7 rounded-3xl border border-[#EAE5DC] bg-white p-5 sm:p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-base font-bold tracking-tight text-[#1F1F1F]">
                Marketplace Funnel
              </h3>
              <p className="text-[11px] font-medium text-[#8C857B]">
                Live conversion across onboarding, verification & shift fulfillment
              </p>
            </div>

            <div className="inline-flex rounded-full border border-[#E8E2D9] bg-[#FAF8F5] p-1 text-[11px] font-semibold">
              <button
                type="button"
                onClick={() => setPipelineTab('operations')}
                className={`rounded-full px-3 py-1 transition-all btn-tactile ${
                  pipelineTab === 'operations'
                    ? 'bg-[#232323] text-white shadow-xs'
                    : 'text-[#736D65] hover:text-[#1F1F1F]'
                }`}
              >
                Operations
              </button>
              <button
                type="button"
                onClick={() => setPipelineTab('attendance')}
                className={`rounded-full px-3 py-1 transition-all btn-tactile ${
                  pipelineTab === 'attendance'
                    ? 'bg-[#232323] text-white shadow-xs'
                    : 'text-[#736D65] hover:text-[#1F1F1F]'
                }`}
              >
                Attendance
              </button>
            </div>
          </div>

          <div key={pipelineTab} className="mt-5 space-y-3.5">
            {funnelRows.map((row, idx) => {
              const pct = Math.min(100, Math.round((row.count / row.total) * 100));
              const visualWidth = row.count > 0 ? Math.max(pct, 14) : 0;

              return (
                <div key={row.label} className="flex items-center gap-3">
                  <div className="w-28 sm:w-32 shrink-0 text-xs font-semibold text-[#3B3732] truncate">
                    {row.label}
                  </div>

                  <div className="striped-track relative h-7 flex-1 overflow-hidden rounded-xl border border-[#ECE7DF]">
                    {visualWidth > 0 && (
                      <div
                        className={`animate-bar-expand flex h-full items-center justify-end rounded-xl px-2.5 text-[11px] font-bold ${row.color} ${row.textColor} shadow-xs`}
                        style={{
                          width: `${visualWidth}%`,
                          animationDelay: `${idx * 70}ms`,
                        }}
                      >
                        {pct}%
                      </div>
                    )}
                  </div>

                  <div className="flex shrink-0 items-center gap-2">
                    <span
                      className={`hidden sm:inline-flex items-center rounded-full px-2 py-0.5 text-[10px] font-bold ${
                        row.positive
                          ? 'bg-[#E7F7EE] text-[#178A4B]'
                          : 'bg-[#FDECEC] text-[#D43838]'
                      }`}
                    >
                      {row.badge}
                    </span>
                    <span className="w-9 text-right text-xs font-black text-[#1F1F1F]">
                      {row.count}
                    </span>
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        {/* Donut Chart Card */}
        <div className="lg:col-span-5 rounded-3xl border border-[#EAE5DC] bg-white p-5 sm:p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift">
          <div className="flex items-center justify-between gap-2">
            <div>
              <h3 className="text-base font-bold tracking-tight text-[#1F1F1F]">
                Shift Breakdown
              </h3>
              <p className="text-[11px] font-medium text-[#8C857B]">
                Attendance & booking distribution
              </p>
            </div>

            <div className="inline-flex rounded-full border border-[#E8E2D9] bg-[#FAF8F5] p-1 text-[11px] font-semibold">
              <button
                type="button"
                onClick={() => {
                  setDonutMode('attendance');
                  setActiveSlice(null);
                }}
                className={`rounded-full px-2.5 py-1 btn-tactile ${
                  donutMode === 'attendance'
                    ? 'bg-[#F37021] text-white shadow-xs'
                    : 'text-[#736D65] hover:text-[#1F1F1F]'
                }`}
              >
                Gate
              </button>
              <button
                type="button"
                onClick={() => {
                  setDonutMode('bookings');
                  setActiveSlice(null);
                }}
                className={`rounded-full px-2.5 py-1 btn-tactile ${
                  donutMode === 'bookings'
                    ? 'bg-[#F37021] text-white shadow-xs'
                    : 'text-[#736D65] hover:text-[#1F1F1F]'
                }`}
              >
                Bookings
              </button>
            </div>
          </div>

          <div className="mt-5 flex flex-col sm:flex-row items-center justify-between gap-5">
            {/* SVG Donut */}
            <div className="relative flex h-40 w-40 shrink-0 items-center justify-center">
              <svg viewBox="0 0 132 132" className="h-full w-full -rotate-90">
                <circle
                  cx="66"
                  cy="66"
                  r={radius}
                  fill="none"
                  stroke="#F1ECE4"
                  strokeWidth="16"
                />
                {donutTotal > 0 &&
                  donutSegments.map((seg) => {
                    if (seg.value === 0) return null;
                    const isFocused = activeSlice === seg.id;
                    return (
                      <circle
                        key={seg.id}
                        cx="66"
                        cy="66"
                        r={radius}
                        fill="none"
                        stroke={seg.color}
                        strokeWidth={isFocused ? 20 : 16}
                        strokeLinecap="round"
                        strokeDasharray={`${Math.max(seg.length - 4, 2)} ${circumference}`}
                        strokeDashoffset={-seg.offset}
                        className="cursor-pointer transition-all duration-300"
                        onMouseEnter={() => setActiveSlice(seg.id)}
                        onMouseLeave={() => setActiveSlice(null)}
                        onClick={() =>
                          setActiveSlice((prev) => (prev === seg.id ? null : seg.id))
                        }
                      />
                    );
                  })}
              </svg>
              <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center text-center">
                <span className="text-[10px] font-semibold uppercase tracking-wider text-[#8C857B]">
                  {activeSlice
                    ? donutSlices.find((s) => s.id === activeSlice)?.label
                    : donutMode === 'attendance'
                      ? 'Records'
                      : 'Bookings'}
                </span>
                <span className="text-xl font-black text-[#1F1F1F]">
                  {activeSlice
                    ? donutSlices.find((s) => s.id === activeSlice)?.value
                    : donutTotal}
                </span>
                <span className="mt-0.5 rounded-full bg-[#E7F7EE] px-2 py-0.5 text-[10px] font-bold text-[#178A4B]">
                  {attendanceRate}% present
                </span>
              </div>
            </div>

            {/* Interactive Legend */}
            <div className="w-full space-y-2">
              {donutSlices.map((slice) => {
                const pct = donutTotal > 0 ? Math.round((slice.value / donutTotal) * 100) : 0;
                const isSelected = activeSlice === slice.id;
                return (
                  <button
                    key={slice.id}
                    type="button"
                    onClick={() =>
                      setActiveSlice((prev) => (prev === slice.id ? null : slice.id))
                    }
                    className={`flex w-full items-center justify-between rounded-xl border px-3 py-2 text-left text-xs transition-all btn-tactile ${
                      isSelected
                        ? 'border-[#F37021] bg-[#FFF7F1] shadow-xs'
                        : 'border-[#EFE9E0] bg-[#FAF8F5] hover:border-[#DDD4C7]'
                    }`}
                  >
                    <div className="flex items-center gap-2">
                      <span
                        className="h-2.5 w-2.5 rounded-full shrink-0"
                        style={{ backgroundColor: slice.color }}
                      />
                      <span className="font-semibold text-[#1F1F1F]">{slice.label}</span>
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="text-[11px] font-medium text-[#8C857B]">{pct}%</span>
                      <span className="font-black text-[#1F1F1F]">{slice.value}</span>
                    </div>
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      </div>

      {/* Bottom Row: Action Queues + Operations Pulse / Quick Links */}
      <div
        className="grid grid-cols-1 gap-5 lg:grid-cols-12 animate-fade-up"
        style={{ animationDelay: '140ms' }}
      >
        {/* Priority Queues (Leaderboard Card Style) */}
        <div className="lg:col-span-6 rounded-3xl border border-[#EAE5DC] bg-white p-5 sm:p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift">
          <div className="flex items-center justify-between">
            <div>
              <h3 className="text-base font-bold tracking-tight text-[#1F1F1F]">
                Priority Queues
              </h3>
              <p className="text-[11px] font-medium text-[#8C857B]">
                Click any queue to review pending items
              </p>
            </div>
            <Link
              href="/admin/complaints"
              className="inline-flex items-center gap-1 rounded-full border border-[#E8E2D9] bg-[#FAF8F5] px-3 py-1 text-[11px] font-semibold text-[#1F1F1F] hover:border-[#F37021]/40 btn-tactile"
            >
              <span>All Queues</span>
              <ArrowUpRight className="h-3 w-3 text-[#F37021]" />
            </Link>
          </div>

          <div className="mt-4 space-y-3">
            {/* Queue 1: Complaints */}
            <Link
              href="/admin/complaints"
              className="group block rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-4 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl bg-rose-100 text-rose-600 transition-transform group-hover:scale-105">
                    <AlertOctagon className="h-5 w-5" />
                  </div>
                  <div>
                    <div className="text-sm font-bold text-[#1F1F1F]">Complaints & Disputes</div>
                    <div className="text-[11px] text-[#736D65]">
                      Grievance triage between workers & owners
                    </div>
                  </div>
                </div>
                <span className="text-xs font-bold text-[#8C857B] group-hover:text-[#F37021]">
                  #1
                </span>
              </div>
              <div className="mt-3 grid grid-cols-3 gap-2 border-t border-[#EAE4DB] pt-2.5 text-center">
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Open</div>
                  <div className="text-xs font-black text-rose-600">{m.complaints.open}</div>
                </div>
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">In Review</div>
                  <div className="text-xs font-black text-[#F37021]">{m.complaints.under_review}</div>
                </div>
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Resolved</div>
                  <div className="text-xs font-black text-emerald-600">{m.complaints.resolved}</div>
                </div>
              </div>
            </Link>

            {/* Queue 2: Worker Photo Reviews */}
            <Link
              href="/admin/worker-verification"
              className="group block rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-4 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl bg-amber-100 text-amber-700 transition-transform group-hover:scale-105">
                    <FileCheck2 className="h-5 w-5" />
                  </div>
                  <div>
                    <div className="text-sm font-bold text-[#1F1F1F]">Worker Photo Reviews</div>
                    <div className="text-[11px] text-[#736D65]">
                      Post-registration selfie & profile verification
                    </div>
                  </div>
                </div>
                <span className="text-xs font-bold text-[#8C857B] group-hover:text-[#F37021]">
                  #2
                </span>
              </div>
              <div className="mt-3 grid grid-cols-3 gap-2 border-t border-[#EAE4DB] pt-2.5 text-center">
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Awaiting</div>
                  <div className="text-xs font-black text-[#F37021]">
                    {m.users.unreviewed_workers}
                  </div>
                </div>
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Active</div>
                  <div className="text-xs font-black text-emerald-600">
                    {m.users.active_workers}
                  </div>
                </div>
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Suspended</div>
                  <div className="text-xs font-black text-rose-600">
                    {m.users.suspended_workers}
                  </div>
                </div>
              </div>
            </Link>

            {/* Queue 3: First Job & Business KYC */}
            <Link
              href="/admin/job-approvals"
              className="group block rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-4 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl bg-[#FFF0E5] text-[#F37021] transition-transform group-hover:scale-105">
                    <CheckCircle2 className="h-5 w-5" />
                  </div>
                  <div>
                    <div className="text-sm font-bold text-[#1F1F1F]">First Job Approvals</div>
                    <div className="text-[11px] text-[#736D65]">
                      Admin gate for first-time venue job posts
                    </div>
                  </div>
                </div>
                <span className="text-xs font-bold text-[#8C857B] group-hover:text-[#F37021]">
                  #3
                </span>
              </div>
              <div className="mt-3 grid grid-cols-3 gap-2 border-t border-[#EAE4DB] pt-2.5 text-center">
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">In Review</div>
                  <div className="text-xs font-black text-[#F37021]">
                    {m.jobs.pending_approval_jobs}
                  </div>
                </div>
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Published</div>
                  <div className="text-xs font-black text-emerald-600">{m.jobs.published_jobs}</div>
                </div>
                <div>
                  <div className="text-[10px] font-medium text-[#8C857B]">Biz Pending</div>
                  <div className="text-xs font-black text-[#1F1F1F]">
                    {m.users.pending_business_verifications}
                  </div>
                </div>
              </div>
            </Link>
          </div>
        </div>

        {/* Operations Pulse (AI Insight Warm Peach Card Style) + Quick Links */}
        <div className="lg:col-span-6 flex flex-col gap-5">
          <div className="ai-insight-surface rounded-3xl border border-[#F2DFCE] p-5 sm:p-6 shadow-[0_2px_12px_rgba(243,112,33,0.06)] card-hover-lift">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <Sparkles className="h-4 w-4 text-[#F37021]" />
                <h3 className="text-base font-bold tracking-tight text-[#1F1F1F]">
                  Operations Pulse
                </h3>
                <span className="rounded-full bg-[#FFE9D6] px-2.5 py-0.5 text-[10px] font-bold text-[#D4550C]">
                  Live Metrics
                </span>
              </div>
              <span className="text-[11px] font-semibold text-[#8C857B]">Ghazipur District</span>
            </div>

            <div className="mt-4 rounded-2xl border border-[#F3E3D4] bg-white/85 p-4 backdrop-blur-xs">
              <div className="flex flex-wrap items-center gap-1.5">
                <span className="rounded-md bg-[#FFF1E4] px-2 py-0.5 text-[10px] font-bold text-[#D4550C]">
                  #QueueHealth
                </span>
                <span className="rounded-md bg-[#F4F0EA] px-2 py-0.5 text-[10px] font-bold text-[#3B3732]">
                  {pendingBacklog} Pending Items
                </span>
              </div>

              <h4 className="mt-2.5 text-sm font-bold text-[#1F1F1F]">
                {pendingBacklog === 0
                  ? 'All moderation & verification queues are clear'
                  : `${pendingBacklog} items ready for admin action`}
              </h4>
              <p className="mt-1 text-xs leading-relaxed text-[#625C55]">
                {m.users.pending_business_verifications} business KYC requests,{' '}
                {m.jobs.pending_approval_jobs} first-job approvals, {m.users.unreviewed_workers}{' '}
                worker photo reviews, and {openComplaintsCount} active complaints.
              </p>

              {/* Segmented Orange Dot Confidence / Health Meter */}
              <div className="mt-4">
                <div className="flex items-center justify-between text-xs font-bold text-[#1F1F1F]">
                  <span>Platform Readiness</span>
                  <span className="text-[#F37021]">{healthScore}%</span>
                </div>
                <div className="mt-2 flex items-center gap-1.5">
                  {Array.from({ length: totalDots }).map((_, index) => {
                    const active = index < filledDots;
                    return (
                      <span
                        key={index}
                        className={`h-3.5 w-3.5 rounded-full transition-all duration-300 ${
                          active
                            ? 'bg-[#F37021] shadow-[0_2px_6px_rgba(243,112,33,0.35)]'
                            : 'bg-[#EDE6DC]'
                        }`}
                      />
                    );
                  })}
                </div>
              </div>
            </div>
          </div>

          {/* Quick Links Card */}
          <div className="flex-1 rounded-3xl border border-[#EAE5DC] bg-white p-5 sm:p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold uppercase tracking-wider text-[#736D65]">
                Quick Access
              </h3>
              <span className="text-[11px] font-semibold text-[#9E968B]">4 Shortcuts</span>
            </div>

            <div className="mt-4 grid grid-cols-2 gap-3">
              <Link
                href="/admin/workers"
                className="group flex items-center gap-3 rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-3.5 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
              >
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-white text-[#F37021] shadow-2xs group-hover:bg-[#F37021] group-hover:text-white transition-colors">
                  <Users className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <div className="truncate text-xs font-bold text-[#1F1F1F]">Workers</div>
                  <div className="text-[10px] text-[#8C857B]">{m.users.total_workers} profiles</div>
                </div>
              </Link>

              <Link
                href="/admin/owners"
                className="group flex items-center gap-3 rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-3.5 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
              >
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-white text-[#232323] shadow-2xs group-hover:bg-[#232323] group-hover:text-white transition-colors">
                  <UserCheck className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <div className="truncate text-xs font-bold text-[#1F1F1F]">Owners</div>
                  <div className="text-[10px] text-[#8C857B]">{m.users.total_owners} accounts</div>
                </div>
              </Link>

              <Link
                href="/admin/categories"
                className="group flex items-center gap-3 rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-3.5 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
              >
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-white text-[#F37021] shadow-2xs group-hover:bg-[#F37021] group-hover:text-white transition-colors">
                  <Layers className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <div className="truncate text-xs font-bold text-[#1F1F1F]">Categories</div>
                  <div className="text-[10px] text-[#8C857B]">Roles & skills</div>
                </div>
              </Link>

              <Link
                href="/admin/analytics"
                className="group flex items-center gap-3 rounded-2xl border border-[#EFE9E0] bg-[#FAF8F5] p-3.5 hover:border-[#F37021]/45 hover:bg-[#FFF9F4] btn-tactile"
              >
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-white text-[#232323] shadow-2xs group-hover:bg-[#232323] group-hover:text-white transition-colors">
                  <BarChart3 className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <div className="truncate text-xs font-bold text-[#1F1F1F]">Analytics</div>
                  <div className="text-[10px] text-[#8C857B]">Attendance KPIs</div>
                </div>
              </Link>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
