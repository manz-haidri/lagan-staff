'use client';

import React, { useEffect, useState } from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import {
  LayoutDashboard,
  ClipboardCheck,
  Users,
  Building2,
  Briefcase,
  CalendarCheck,
  Settings,
  ShieldCheck,
  UserCheck,
  AlertOctagon,
  BarChart3,
  Layers,
  UserX,
  FileCheck2,
  PanelLeftClose,
  PanelLeftOpen,
  ChevronRight,
  X,
} from 'lucide-react';
import { supabase, isSupabaseConfigured } from '@/lib/supabase';

interface SidebarProps {
  isOpen: boolean;
  onClose?: () => void;
}

interface NavItem {
  label: string;
  href: string;
  icon: React.ComponentType<{ className?: string }>;
}

interface NavSection {
  title: string;
  items: NavItem[];
}

export const navSections: NavSection[] = [
  {
    title: 'Main Menu',
    items: [
      { label: 'Dashboard', href: '/admin/dashboard', icon: LayoutDashboard },
      { label: 'Business Verifications', href: '/admin/business-verifications', icon: Building2 },
      { label: 'First Job Approvals', href: '/admin/job-approvals', icon: ClipboardCheck },
      { label: 'Worker Review', href: '/admin/worker-verification', icon: FileCheck2 },
    ],
  },
  {
    title: 'Records',
    items: [
      { label: 'Workers', href: '/admin/workers', icon: Users },
      { label: 'Owners', href: '/admin/owners', icon: UserCheck },
      { label: 'Businesses', href: '/admin/businesses', icon: Building2 },
      { label: 'Jobs', href: '/admin/jobs', icon: Briefcase },
      { label: 'Bookings & Shifts', href: '/admin/bookings', icon: CalendarCheck },
    ],
  },
  {
    title: 'Intelligence & System',
    items: [
      { label: 'Complaints Queue', href: '/admin/complaints', icon: AlertOctagon },
      { label: 'No-Show Incidents', href: '/admin/no-shows', icon: UserX },
      { label: 'Categories & Skills', href: '/admin/categories', icon: Layers },
      { label: 'Platform Analytics', href: '/admin/analytics', icon: BarChart3 },
      { label: 'Settings', href: '/admin/settings', icon: Settings },
    ],
  },
];

export const Sidebar: React.FC<SidebarProps> = ({ isOpen, onClose }) => {
  const pathname = usePathname();
  const [collapsed, setCollapsed] = useState(false);
  const [adminEmail, setAdminEmail] = useState<string | null>(null);

  useEffect(() => {
    if (!isSupabaseConfigured) return;
    supabase.auth.getUser().then(({ data }) => {
      setAdminEmail(data.user?.email ?? null);
    });
  }, []);

  const displayName = adminEmail ? adminEmail.split('@')[0] : 'Administrator';
  const initials = displayName.slice(0, 2).toUpperCase();

  return (
    <>
      {/* Backdrop for mobile */}
      {isOpen && (
        <div
          className="fixed inset-0 z-40 bg-[#1F1F1F]/35 backdrop-blur-xs lg:hidden animate-fade-up"
          onClick={onClose}
        />
      )}

      <div className="lg:p-3.5 lg:pr-0 shrink-0">
        <aside
          className={`fixed top-3 bottom-3 left-3 z-50 flex flex-col rounded-3xl border border-[#E8E2D9] sidebar-warm-surface shadow-[0_12px_36px_rgba(24,20,16,0.06)] transition-all duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] lg:static lg:h-[calc(100vh-1.75rem)] lg:sticky lg:top-3.5 lg:translate-x-0 ${
            collapsed ? 'lg:w-[78px]' : 'w-64'
          } ${isOpen ? 'translate-x-0 w-64' : '-translate-x-[115%] lg:translate-x-0'}`}
        >
          {/* Brand Header */}
          <div className={`flex h-16 items-center justify-between px-4 ${collapsed ? 'lg:justify-center lg:px-2' : 'px-5'}`}>
            <Link
              href="/admin/dashboard"
              className="flex items-center gap-2.5 group"
              onClick={onClose}
            >
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-gradient-to-br from-[#F37021] to-[#E05A0E] text-white shadow-[0_4px_12px_rgba(243,112,33,0.32)] transition-transform duration-200 group-hover:scale-105 group-active:scale-95">
                <ShieldCheck className="h-5 w-5" />
              </div>
              {!collapsed && (
                <div className="leading-tight">
                  <div className="text-[15px] font-black tracking-tight text-[#1F1F1F]">
                    Lagan<span className="text-[#F37021]">Staff</span>
                  </div>
                  <div className="text-[10px] font-semibold uppercase tracking-wider text-[#8C857B]">
                    Control Center
                  </div>
                </div>
              )}
            </Link>

            <button
              type="button"
              onClick={() => setCollapsed(!collapsed)}
              title={collapsed ? 'Expand sidebar' : 'Collapse sidebar'}
              className="hidden lg:flex h-8 w-8 items-center justify-center rounded-lg text-[#736D65] hover:bg-[#EFEAE2] hover:text-[#1F1F1F] btn-tactile"
            >
              {collapsed ? <PanelLeftOpen className="h-4 w-4" /> : <PanelLeftClose className="h-4 w-4" />}
            </button>

            <button
              type="button"
              onClick={onClose}
              className="flex lg:hidden h-8 w-8 items-center justify-center rounded-lg text-[#736D65] hover:bg-[#EFEAE2]"
              aria-label="Close navigation"
            >
              <X className="h-4 w-4" />
            </button>
          </div>

          {/* Navigation Sections */}
          <nav className="flex-1 space-y-5 overflow-y-auto px-3 py-3">
            {navSections.map((sec) => (
              <div key={sec.title} className="space-y-1">
                {!collapsed && (
                  <div className="px-3 pb-1 text-[10px] font-bold uppercase tracking-wider text-[#9E968B]">
                    {sec.title}
                  </div>
                )}
                {sec.items.map((item) => {
                  const Icon = item.icon;
                  const isActive = pathname === item.href || pathname.startsWith(`${item.href}/`);

                  return (
                    <Link
                      key={item.href}
                      href={item.href}
                      onClick={onClose}
                      title={collapsed ? item.label : undefined}
                      className={`group flex items-center rounded-xl px-3 py-2.5 text-xs font-medium btn-tactile ${
                        collapsed ? 'justify-center px-2' : 'justify-between'
                      } ${
                        isActive
                          ? 'bg-[#232323] text-white font-semibold shadow-[0_6px_16px_rgba(31,31,31,0.18)]'
                          : 'text-[#5A554E] hover:bg-[#EFEAE2]/85 hover:text-[#1F1F1F] hover:translate-x-0.5'
                      }`}
                    >
                      <div className="flex items-center gap-2.5 min-w-0">
                        <Icon
                          className={`h-4 w-4 shrink-0 transition-transform duration-200 group-hover:scale-110 ${
                            isActive ? 'text-[#F37021]' : 'text-[#8C857B] group-hover:text-[#1F1F1F]'
                          }`}
                        />
                        {!collapsed && <span className="truncate">{item.label}</span>}
                      </div>
                      {!collapsed && isActive && (
                        <span className="h-1.5 w-1.5 rounded-full bg-[#F37021]" />
                      )}
                    </Link>
                  );
                })}
              </div>
            ))}
          </nav>

          {/* Profile Card Footer */}
          <div className="p-3 pt-1">
            <Link
              href="/admin/settings"
              onClick={onClose}
              title={collapsed ? `${displayName} (Settings)` : undefined}
              className={`flex items-center rounded-2xl border border-[#EAE4DB] bg-white p-2.5 shadow-[0_2px_10px_rgba(24,20,16,0.04)] hover:border-[#F37021]/40 hover:shadow-sm btn-tactile ${
                collapsed ? 'justify-center' : 'justify-between gap-2.5'
              }`}
            >
              <div className="flex items-center gap-2.5 min-w-0">
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-gradient-to-br from-[#FFF0E5] to-[#FFDCC4] text-xs font-black text-[#D4550C] border border-[#F37021]/20">
                  {initials}
                </div>
                {!collapsed && (
                  <div className="min-w-0">
                    <div className="truncate text-xs font-bold text-[#1F1F1F] capitalize">
                      {displayName}
                    </div>
                    <div className="truncate text-[10px] font-medium text-[#8C857B]">
                      {adminEmail || 'Ghazipur Admin'}
                    </div>
                  </div>
                )}
              </div>
              {!collapsed && <ChevronRight className="h-3.5 w-3.5 shrink-0 text-[#9E968B]" />}
            </Link>
          </div>
        </aside>
      </div>
    </>
  );
};
