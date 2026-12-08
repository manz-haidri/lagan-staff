'use client';

import React, { useMemo, useRef, useState, useEffect } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import {
  Menu,
  LogOut,
  Search,
  Plus,
  Bell,
  Settings,
  ArrowUpRight,
  Building2,
  ClipboardCheck,
  FileCheck2,
  Layers,
  AlertOctagon,
} from 'lucide-react';
import { navSections } from './Sidebar';
import { supabase, isSupabaseConfigured } from '@/lib/supabase';

interface TopNavProps {
  onMenuToggle: () => void;
}

const quickActions = [
  {
    label: 'Verify Businesses',
    desc: 'Review pending business KYC',
    href: '/admin/business-verifications',
    icon: Building2,
  },
  {
    label: 'First Job Approvals',
    desc: 'Approve first-time job posts',
    href: '/admin/job-approvals',
    icon: ClipboardCheck,
  },
  {
    label: 'Worker Photo Reviews',
    desc: 'Inspect new worker profiles',
    href: '/admin/worker-verification',
    icon: FileCheck2,
  },
  {
    label: 'Complaints Queue',
    desc: 'Triage open disputes',
    href: '/admin/complaints',
    icon: AlertOctagon,
  },
  {
    label: 'Add Category / Skill',
    desc: 'Manage marketplace taxonomy',
    href: '/admin/categories',
    icon: Layers,
  },
];

export const TopNav: React.FC<TopNavProps> = ({ onMenuToggle }) => {
  const router = useRouter();
  const [searchQuery, setSearchQuery] = useState('');
  const [searchFocused, setSearchFocused] = useState(false);
  const [quickAddOpen, setQuickAddOpen] = useState(false);
  const [loggingOut, setLoggingOut] = useState(false);

  const searchRef = useRef<HTMLDivElement>(null);
  const quickRef = useRef<HTMLDivElement>(null);

  const allRoutes = useMemo(
    () =>
      navSections.flatMap((section) =>
        section.items.map((item) => ({
          ...item,
          section: section.title,
        }))
      ),
    []
  );

  const matchingRoutes = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return allRoutes.slice(0, 6);
    return allRoutes.filter(
      (r) =>
        r.label.toLowerCase().includes(q) ||
        r.section.toLowerCase().includes(q) ||
        r.href.toLowerCase().includes(q)
    );
  }, [allRoutes, searchQuery]);

  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (searchRef.current && !searchRef.current.contains(e.target as Node)) {
        setSearchFocused(false);
      }
      if (quickRef.current && !quickRef.current.contains(e.target as Node)) {
        setQuickAddOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  const handleLogout = async () => {
    setLoggingOut(true);
    try {
      if (isSupabaseConfigured) {
        await supabase.auth.signOut();
      }
    } finally {
      router.push('/login');
    }
  };

  return (
    <header className="sticky top-0 z-30 flex w-full items-center justify-between gap-3 px-4 pb-3 pt-4 lg:px-8">
      {/* Left: Mobile Menu + Pill Search */}
      <div className="flex flex-1 items-center gap-3 min-w-0">
        <button
          type="button"
          onClick={onMenuToggle}
          className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full border border-[#E8E2D9] bg-white text-[#1F1F1F] shadow-xs hover:border-[#F37021]/40 lg:hidden btn-tactile"
          aria-label="Toggle navigation"
        >
          <Menu className="h-5 w-5" />
        </button>

        <div ref={searchRef} className="relative w-full max-w-sm">
          <div
            className={`flex items-center gap-2.5 rounded-full border bg-white px-4 py-2 shadow-[0_2px_10px_rgba(24,20,16,0.03)] transition-all duration-200 ${
              searchFocused
                ? 'border-[#F37021] ring-3 ring-[#F37021]/12'
                : 'border-[#E8E2D9] hover:border-[#D5CCB9]'
            }`}
          >
            <Search className="h-4 w-4 shrink-0 text-[#8C857B]" />
            <input
              type="text"
              value={searchQuery}
              onFocus={() => setSearchFocused(true)}
              onChange={(e) => setSearchQuery(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && matchingRoutes.length > 0) {
                  setSearchFocused(false);
                  router.push(matchingRoutes[0].href);
                } else if (e.key === 'Escape') {
                  setSearchFocused(false);
                }
              }}
              placeholder="Jump to workers, jobs, verifications..."
              className="w-full bg-transparent text-xs font-medium text-[#1F1F1F] placeholder-[#9E968B] focus:outline-none"
            />
            {searchQuery && (
              <button
                type="button"
                onClick={() => setSearchQuery('')}
                className="rounded-full px-1.5 py-0.5 text-[10px] font-bold text-[#8C857B] hover:bg-[#F4F0EA] hover:text-[#1F1F1F]"
              >
                Clear
              </button>
            )}
          </div>

          {searchFocused && (
            <div className="animate-pop-in absolute left-0 right-0 top-12 z-50 overflow-hidden rounded-2xl border border-[#E8E2D9] bg-white p-1.5 shadow-[0_16px_40px_rgba(24,20,16,0.12)]">
              <div className="px-3 py-1.5 text-[10px] font-bold uppercase tracking-wider text-[#9E968B]">
                Quick Navigation
              </div>
              {matchingRoutes.length > 0 ? (
                <div className="max-h-64 overflow-y-auto space-y-0.5">
                  {matchingRoutes.map((route) => {
                    const Icon = route.icon;
                    return (
                      <Link
                        key={route.href}
                        href={route.href}
                        onClick={() => {
                          setSearchFocused(false);
                          setSearchQuery('');
                        }}
                        className="flex items-center justify-between rounded-xl px-3 py-2 text-xs font-medium text-[#3B3732] hover:bg-[#FAF6F0] hover:text-[#1F1F1F] btn-tactile"
                      >
                        <div className="flex items-center gap-2.5">
                          <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-[#F4F0EA] text-[#F37021]">
                            <Icon className="h-3.5 w-3.5" />
                          </span>
                          <div>
                            <div className="font-semibold text-[#1F1F1F]">{route.label}</div>
                            <div className="text-[10px] text-[#8C857B]">{route.section}</div>
                          </div>
                        </div>
                        <ArrowUpRight className="h-3.5 w-3.5 text-[#9E968B]" />
                      </Link>
                    );
                  })}
                </div>
              ) : (
                <div className="px-3 py-4 text-center text-xs text-[#8C857B]">
                  No matching console pages found.
                </div>
              )}
            </div>
          )}
        </div>
      </div>

      {/* Right: Quick Action Pill + Circular Icon Buttons */}
      <div className="flex items-center gap-2">
        <div ref={quickRef} className="relative">
          <button
            type="button"
            onClick={() => setQuickAddOpen((prev) => !prev)}
            className="inline-flex items-center gap-1.5 rounded-full bg-[#232323] px-4 py-2 text-xs font-semibold text-white shadow-[0_4px_14px_rgba(31,31,31,0.18)] hover:bg-[#333333] btn-tactile"
          >
            <Plus
              className={`h-3.5 w-3.5 text-[#F37021] transition-transform duration-200 ${
                quickAddOpen ? 'rotate-45' : ''
              }`}
            />
            <span className="hidden sm:inline">Quick Action</span>
            <span className="sm:hidden">Action</span>
          </button>

          {quickAddOpen && (
            <div className="animate-pop-in absolute right-0 top-12 z-50 w-64 overflow-hidden rounded-2xl border border-[#E8E2D9] bg-white p-1.5 shadow-[0_16px_40px_rgba(24,20,16,0.14)]">
              <div className="px-3 py-1.5 text-[10px] font-bold uppercase tracking-wider text-[#9E968B]">
                Review & Operations
              </div>
              <div className="space-y-0.5">
                {quickActions.map((act) => {
                  const Icon = act.icon;
                  return (
                    <Link
                      key={act.href}
                      href={act.href}
                      onClick={() => setQuickAddOpen(false)}
                      className="flex items-center gap-2.5 rounded-xl px-3 py-2 hover:bg-[#FFF6EE] btn-tactile group"
                    >
                      <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-[#F4F0EA] text-[#1F1F1F] group-hover:bg-[#F37021] group-hover:text-white transition-colors">
                        <Icon className="h-4 w-4" />
                      </span>
                      <div className="min-w-0">
                        <div className="text-xs font-bold text-[#1F1F1F]">{act.label}</div>
                        <div className="truncate text-[10px] text-[#8C857B]">{act.desc}</div>
                      </div>
                    </Link>
                  );
                })}
              </div>
            </div>
          )}
        </div>

        <Link
          href="/admin/complaints"
          title="Complaints & Moderation Alerts"
          className="relative flex h-9 w-9 items-center justify-center rounded-full border border-[#E8E2D9] bg-white text-[#3B3732] shadow-xs hover:border-[#F37021]/40 hover:bg-[#FFF9F4] hover:text-[#F37021] btn-tactile"
        >
          <Bell className="h-4 w-4" />
          <span className="absolute right-2 top-2 h-2 w-2 rounded-full bg-[#F37021]">
            <span className="absolute inset-0 rounded-full bg-[#F37021] animate-pulse-ring" />
          </span>
        </Link>

        <Link
          href="/admin/settings"
          title="Platform Settings"
          className="hidden sm:flex h-9 w-9 items-center justify-center rounded-full border border-[#E8E2D9] bg-white text-[#3B3732] shadow-xs hover:border-[#F37021]/40 hover:bg-[#FFF9F4] hover:text-[#1F1F1F] btn-tactile"
        >
          <Settings className="h-4 w-4" />
        </Link>

        <button
          type="button"
          onClick={handleLogout}
          disabled={loggingOut}
          title="Sign Out"
          className="flex h-9 w-9 items-center justify-center rounded-full border border-[#E8E2D9] bg-white text-[#736D65] shadow-xs hover:border-rose-300 hover:bg-rose-50 hover:text-rose-600 disabled:opacity-50 btn-tactile"
        >
          <LogOut className="h-4 w-4" />
        </button>
      </div>
    </header>
  );
};
