'use client';

import React, { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { AdminShell } from '@/components/layout/AdminShell';
import {
  ShieldCheck,
  Server,
  Lock,
  LogOut,
  User,
  Sliders,
  FileCheck2,
} from 'lucide-react';
import { supabase, isSupabaseConfigured } from '@/lib/supabase';

export default function AdminSettingsPage() {
  const router = useRouter();
  const [loggingOut, setLoggingOut] = useState(false);
  const [adminEmail, setAdminEmail] = useState<string | null>(null);

  useEffect(() => {
    if (!isSupabaseConfigured) return;
    supabase.auth.getUser().then(({ data }) => {
      setAdminEmail(data.user?.email ?? null);
    });
  }, []);

  const handleLogout = async () => {
    setLoggingOut(true);
    if (isSupabaseConfigured) {
      await supabase.auth.signOut();
    }
    router.push('/login');
  };

  return (
    <AdminShell>
      {/* Header */}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between animate-fade-up">
        <div>
          <h1 className="text-2xl font-black tracking-tight text-[#1F1F1F]">
            Platform Settings & Control
          </h1>
          <p className="text-xs text-[#736D65] font-medium">
            Administrative governance parameters for LaganStaff marketplace in Ghazipur.
          </p>
        </div>

        <button
          onClick={handleLogout}
          disabled={loggingOut}
          className="inline-flex items-center gap-1.5 rounded-full border border-rose-200 bg-rose-50 px-4 py-2 text-xs font-semibold text-rose-700 hover:bg-rose-100 disabled:opacity-50 shadow-xs btn-tactile"
        >
          <LogOut className="h-3.5 w-3.5" />
          <span>{loggingOut ? 'Signing out...' : 'Sign Out Administrator'}</span>
        </button>
      </div>

      {/* Admin Profile Card */}
      <div className="mt-6 rounded-3xl border border-[#EAE5DC] bg-white p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift animate-fade-up">
        <h2 className="text-sm font-bold text-[#1F1F1F] flex items-center gap-2">
          <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-[#FFF1E4] text-[#F37021]">
            <User className="h-4 w-4" />
          </span>
          Active Administrator Profile
        </h2>

        <div className="mt-4 grid grid-cols-1 sm:grid-cols-3 gap-4 text-xs">
          <div className="rounded-2xl bg-[#FAF8F5] p-4 border border-[#EFE9E0]">
            <span className="text-[#8C857B] font-medium">Admin Identity</span>
            <div className="font-bold text-[#1F1F1F] mt-1">
              {adminEmail ? 'Authenticated Administrator' : 'Not signed in'}
            </div>
            <div className="text-[11px] text-[#736D65] font-mono mt-0.5">
              {adminEmail || 'Sign in at /login'}
            </div>
          </div>

          <div className="rounded-2xl bg-[#FAF8F5] p-4 border border-[#EFE9E0]">
            <span className="text-[#8C857B] font-medium">Access Control</span>
            <div className="font-bold text-emerald-700 flex items-center gap-1 mt-1">
              <ShieldCheck className="h-4 w-4 text-emerald-600" />
              Allowlist Verified
            </div>
            <div className="text-[11px] text-[#736D65] mt-0.5">public.admin_users table</div>
          </div>

          <div className="rounded-2xl bg-[#FAF8F5] p-4 border border-[#EFE9E0]">
            <span className="text-[#8C857B] font-medium">Session Timezone</span>
            <div className="font-bold text-[#1F1F1F] mt-1">Asia/Kolkata (IST)</div>
            <div className="text-[11px] text-[#736D65] mt-0.5">UTC +05:30</div>
          </div>
        </div>
      </div>

      {/* Operational Constants Card */}
      <div className="mt-6 rounded-3xl border border-[#EAE5DC] bg-white p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift animate-fade-up">
        <h2 className="text-sm font-bold text-[#1F1F1F] flex items-center gap-2">
          <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-[#FFF1E4] text-[#F37021]">
            <Sliders className="h-4 w-4" />
          </span>
          Marketplace Operational Rules & Parameters
        </h2>
        <p className="text-xs text-[#736D65] mt-1">
          Locked core architecture parameters defined in Phase 0 through Phase 8.
        </p>

        <div className="mt-4 grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
          <div className="rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5] space-y-1.5">
            <div className="flex items-center justify-between font-bold text-[#1F1F1F]">
              <span>Hyperlocal District Focus</span>
              <span className="rounded-full bg-[#232323] text-white px-2.5 py-0.5 text-[10px]">LOCKED</span>
            </div>
            <p className="text-[#625C55]">
              Ghazipur District, Uttar Pradesh (Pincode: 233001 and surrounding rural blocks).
            </p>
          </div>

          <div className="rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5] space-y-1.5">
            <div className="flex items-center justify-between font-bold text-[#1F1F1F]">
              <span>Authentication Mechanism</span>
              <span className="rounded-full bg-[#FFE9D6] text-[#D4550C] px-2.5 py-0.5 text-[10px]">SMS-FREE</span>
            </div>
            <p className="text-[#625C55]">
              Phone Number + 4-Digit PIN under the hood via Supabase Email Auth (zero SMS costs).
            </p>
          </div>

          <div className="rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5] space-y-1.5">
            <div className="flex items-center justify-between font-bold text-[#1F1F1F]">
              <span>On-Site Attendance Verification</span>
              <span className="rounded-full bg-[#232323] text-white px-2.5 py-0.5 text-[10px]">4-DIGIT PIN</span>
            </div>
            <p className="text-[#625C55]">
              Every confirmed booking issues a 4-digit checkin_code on Duty Pass. Entered by owner at venue gate.
            </p>
          </div>

          <div className="rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5] space-y-1.5">
            <div className="flex items-center justify-between font-bold text-[#1F1F1F]">
              <span>First-Job Publishing Governance</span>
              <span className="rounded-full bg-[#FFE9D6] text-[#D4550C] px-2.5 py-0.5 text-[10px]">ADMIN GATE</span>
            </div>
            <p className="text-[#625C55]">
              First job posting by verified business requires admin approval. Subsequent jobs auto-publish.
            </p>
          </div>

          <div className="rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5] space-y-1.5">
            <div className="flex items-center justify-between font-bold text-[#1F1F1F]">
              <span>Worker Activation Rule</span>
              <span className="rounded-full bg-[#E7F7EE] text-[#178A4B] px-2.5 py-0.5 text-[10px]">AUTO-ACTIVE</span>
            </div>
            <p className="text-[#625C55]">
              Workers are auto-activated upon onboarding; post-registration review queue does not block shift discovery unless suspended.
            </p>
          </div>

          <div className="rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5] space-y-1.5">
            <div className="flex items-center justify-between font-bold text-[#1F1F1F]">
              <span>Gate Check-in Window</span>
              <span className="rounded-full bg-[#232323] text-white px-2.5 py-0.5 text-[10px]">60m - 120m</span>
            </div>
            <p className="text-[#625C55]">
              Check-in allowed from 60 minutes before scheduled start time up to 120 minutes after start time.
            </p>
          </div>
        </div>
      </div>

      {/* Backend & Security Infrastructure */}
      <div className="mt-6 rounded-3xl border border-[#EAE5DC] bg-white p-6 shadow-[0_2px_12px_rgba(24,20,16,0.03)] card-hover-lift animate-fade-up">
        <h2 className="text-sm font-bold text-[#1F1F1F] flex items-center gap-2">
          <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-[#FFF1E4] text-[#F37021]">
            <Server className="h-4 w-4" />
          </span>
          Backend & Security Infrastructure
        </h2>

        <div className="mt-4 grid grid-cols-1 sm:grid-cols-3 gap-4 text-xs">
          <div className="flex items-start gap-3 rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5]">
            <Lock className="h-4 w-4 text-[#F37021] shrink-0 mt-0.5" />
            <div>
              <div className="font-bold text-[#1F1F1F]">Row-Level Security (RLS)</div>
              <div className="text-[11px] text-[#736D65] mt-0.5">Enforced across all 12 platform tables.</div>
            </div>
          </div>

          <div className="flex items-start gap-3 rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5]">
            <ShieldCheck className="h-4 w-4 text-emerald-600 shrink-0 mt-0.5" />
            <div>
              <div className="font-bold text-[#1F1F1F]">Administrative RPC Isolation</div>
              <div className="text-[11px] text-[#736D65] mt-0.5">Protected with is_admin_user() validation.</div>
            </div>
          </div>

          <div className="flex items-start gap-3 rounded-2xl border border-[#EFE9E0] p-4 bg-[#FAF8F5]">
            <FileCheck2 className="h-4 w-4 text-[#232323] shrink-0 mt-0.5" />
            <div>
              <div className="font-bold text-[#1F1F1F]">Signed Storage Tokens</div>
              <div className="text-[11px] text-[#736D65] mt-0.5">Worker selfies & business proofs private.</div>
            </div>
          </div>
        </div>
      </div>
    </AdminShell>
  );
}
