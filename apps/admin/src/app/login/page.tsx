'use client';

import React, { useState } from 'react';
import { useRouter } from 'next/navigation';
import { ShieldCheck, Lock, AlertCircle } from 'lucide-react';
import { supabase, isSupabaseConfigured } from '@/lib/supabase';
import { ClickRippleLayer } from '@/components/ui/ClickRippleLayer';

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);
    setError(null);

    if (!isSupabaseConfigured) {
      setError('Supabase is not configured in environment.');
      setLoading(false);
      return;
    }

    if (!email.trim() || !password) {
      setError('Email and password are required.');
      setLoading(false);
      return;
    }

    try {
      const { error: signInError } = await supabase.auth.signInWithPassword({
        email: email.trim(),
        password,
      });
      if (signInError) {
        setError('Sign-in failed. Check your credentials.');
        setLoading(false);
        return;
      }
      const { data: allowed } = await supabase.rpc('is_admin_user');
      if (allowed !== true) {
        await supabase.auth.signOut();
        setError('Administrator access required.');
        setLoading(false);
        return;
      }
    } catch {
      setError('Sign-in unavailable. Please try again.');
      setLoading(false);
      return;
    }

    // Navigate to admin platform control center
    router.push('/admin/dashboard');
  };

  return (
    <div className="flex min-h-screen items-center justify-center p-4">
      <ClickRippleLayer />
      <div className="w-full max-w-md rounded-3xl border border-[#E8E2D9] bg-white p-8 shadow-[0_18px_45px_rgba(24,20,16,0.08)] animate-fade-up">
        {/* Brand Icon */}
        <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl bg-gradient-to-br from-[#F37021] to-[#E05A0E] text-white shadow-[0_8px_22px_rgba(243,112,33,0.34)]">
          <ShieldCheck className="h-8 w-8" />
        </div>

        <div className="mt-4 text-center">
          <h1 className="text-2xl font-black tracking-tight text-[#1F1F1F]">
            Lagan<span className="text-[#F37021]">Staff</span> Admin
          </h1>
          <p className="mt-1 text-xs font-medium text-[#736D65]">
            Platform Control Center • Ghazipur District
          </p>
        </div>

        {/* Security Warning Notice */}
        <div className="mt-6 flex items-start gap-2.5 rounded-2xl border border-[#F2DFCE] bg-[#FFF7F0] p-3.5 text-xs text-[#8E3C0A]">
          <AlertCircle className="h-4 w-4 shrink-0 text-[#F37021] mt-0.5" />
          <span>
            Restricted Access: Authorized administrative personnel only. Allowlist verified via public.admin_users table.
          </span>
        </div>

        {error && (
          <div className="mt-4 rounded-2xl border border-rose-200 bg-rose-50 p-3 text-xs font-semibold text-rose-800 animate-pop-in">
            {error}
          </div>
        )}

        {/* Form */}
        <form className="mt-6 space-y-4" onSubmit={handleSubmit}>
          <div>
            <label className="block text-xs font-semibold text-[#3B3732]">Administrator Email</label>
            <input
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="admin@laganstaff.in"
              className="mt-1.5 w-full rounded-xl border border-[#E2DAD0] bg-[#FAF8F5] px-3.5 py-2.5 text-xs text-[#1F1F1F] placeholder-[#9E968B] focus:border-[#F37021] focus:bg-white focus:outline-none"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-[#3B3732]">Security Password / Passkey</label>
            <input
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="••••••••••••"
              className="mt-1.5 w-full rounded-xl border border-[#E2DAD0] bg-[#FAF8F5] px-3.5 py-2.5 text-xs text-[#1F1F1F] placeholder-[#9E968B] focus:border-[#F37021] focus:bg-white focus:outline-none"
            />
          </div>

          <button
            type="submit"
            disabled={loading}
            className="flex w-full items-center justify-center gap-2 rounded-full bg-[#232323] px-4 py-3 text-xs font-semibold text-white shadow-[0_8px_20px_rgba(31,31,31,0.18)] hover:bg-[#343434] disabled:opacity-50 btn-tactile"
          >
            <Lock className="h-4 w-4 text-[#F37021]" />
            <span>{loading ? 'Authenticating...' : 'Sign In to Control Center'}</span>
          </button>
        </form>

        <div className="mt-6 border-t border-[#EFE9E0] pt-4 text-center text-[11px] text-[#9E968B]">
          LaganStaff Marketplace Architecture v1.0 • Phase 8 Complete
        </div>
      </div>
    </div>
  );
}
