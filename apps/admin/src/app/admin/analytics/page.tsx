'use client';

import React, { useEffect, useState } from 'react';
import Link from 'next/link';
import { AdminShell } from '@/components/layout/AdminShell';
import { fetchDashboardMetricsClient, type DashboardMetrics, type DashboardMetricsStatus } from '@/lib/dashboard-service';
import { BarChart3, Users, Building2, CalendarCheck, RefreshCw, Lock } from 'lucide-react';

export default function AdminAnalyticsPage() {
  const [metrics, setMetrics] = useState<DashboardMetrics | null>(null);
  const [status, setStatus] = useState<DashboardMetricsStatus>('ok');
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let active = true;
    const load = async () => {
      const res = await fetchDashboardMetricsClient();
      if (!active) return;
      setMetrics(res.metrics);
      setStatus(res.status);
      setLoading(false);
    };
    void load();
    return () => {
      active = false;
    };
  }, []);

  const cards = metrics && [
    {
      label: 'Attendance rate',
      value:
        metrics.attendance.total_records > 0
          ? Math.round((100 * metrics.attendance.present) / metrics.attendance.total_records) + '%'
          : 'No attendance records',
      icon: BarChart3,
      accent: 'text-[#F37021] bg-[#FFF1E4]',
    },
    {
      label: 'Workers per job',
      value:
        metrics.jobs.total_jobs > 0
          ? (metrics.users.total_workers / metrics.jobs.total_jobs).toFixed(1)
          : 'No jobs',
      icon: Users,
      accent: 'text-[#232323] bg-[#F4F0EA]',
    },
    {
      label: 'Verified businesses',
      value: metrics.users.verified_businesses,
      icon: Building2,
      accent: 'text-[#F37021] bg-[#FFF1E4]',
    },
    {
      label: 'Completed shifts',
      value: metrics.bookings.completed_bookings,
      icon: CalendarCheck,
      accent: 'text-[#232323] bg-[#F4F0EA]',
    },
  ];

  return (
    <AdminShell>
      <div className="animate-fade-up">
        <h1 className="text-2xl font-black tracking-tight text-[#1F1F1F]">Analytics</h1>
        <p className="text-xs font-medium text-[#736D65]">
          Key marketplace performance ratios across Ghazipur shifts & businesses.
        </p>
      </div>

      {loading ? (
        <div className="mt-6 flex items-center gap-2 rounded-3xl border border-[#EAE5DC] bg-white p-6 text-xs font-medium text-[#736D65]">
          <RefreshCw className="h-4 w-4 animate-spin text-[#F37021]" />
          <span>Loading live analytics...</span>
        </div>
      ) : cards ? (
        <dl className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-4 animate-fade-up">
          {cards.map((card) => {
            const Icon = card.icon;
            return (
              <div
                key={card.label}
                className="rounded-3xl border border-[#EAE5DC] bg-white p-5 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift"
              >
                <div className="flex items-center justify-between">
                  <dt className="text-xs font-semibold text-[#736D65]">{card.label}</dt>
                  <span className={`flex h-9 w-9 items-center justify-center rounded-xl ${card.accent}`}>
                    <Icon className="h-4 w-4" />
                  </span>
                </div>
                <dd className="mt-3 text-2xl font-black text-[#1F1F1F]">{card.value}</dd>
              </div>
            );
          })}
        </dl>
      ) : (
        <div
          role="status"
          className="mt-6 rounded-3xl border border-[#EAE5DC] bg-white p-6 text-xs font-medium text-[#736D65]"
        >
          <p>
            {status === 'unauthenticated'
              ? 'Sign in as an Admin to view live analytics.'
              : 'Analytics data is unavailable.'}
          </p>
          {status === 'unauthenticated' && (
            <Link
              href="/login"
              className="mt-3 inline-flex items-center gap-1.5 rounded-full bg-[#232323] px-4 py-2 text-xs font-semibold text-white btn-tactile"
            >
              <Lock className="h-3.5 w-3.5 text-[#F37021]" />
              <span>Sign In</span>
            </Link>
          )}
        </div>
      )}
    </AdminShell>
  );
}
