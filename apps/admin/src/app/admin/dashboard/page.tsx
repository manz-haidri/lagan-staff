import React from 'react';
import { AdminShell } from '@/components/layout/AdminShell';
import { DashboardClient } from '@/components/dashboard/DashboardClient';

export default function AdminDashboardPage() {
  return (
    <AdminShell>
      <DashboardClient />
    </AdminShell>
  );
}
