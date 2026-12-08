import React from 'react';

export default function Loading() {
  return (
    <div className="flex min-h-[60vh] items-center justify-center">
      <div className="flex flex-col items-center gap-3 rounded-3xl border border-[#EAE5DC] bg-white px-8 py-6 shadow-xs">
        <div className="h-8 w-8 animate-spin rounded-full border-3 border-[#F37021] border-t-transparent" />
        <p className="text-xs font-semibold text-[#736D65]">Loading LaganStaff Console...</p>
      </div>
    </div>
  );
}
