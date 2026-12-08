'use client';

import React from 'react';
import { AlertTriangle } from 'lucide-react';

export default function ErrorBoundary({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  return (
    <div className="flex min-h-[60vh] items-center justify-center p-4">
      <div className="w-full max-w-md rounded-3xl border border-rose-200 bg-white p-7 text-center shadow-sm animate-fade-up">
        <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-rose-50 text-rose-600">
          <AlertTriangle className="h-6 w-6" />
        </div>
        <h2 className="mt-4 text-base font-bold text-[#1F1F1F]">An Error Occurred</h2>
        <p className="mt-1 text-xs text-[#736D65]">{error.message || 'Failed to load console data'}</p>
        <button
          type="button"
          onClick={() => reset()}
          className="mt-5 rounded-full bg-[#232323] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#343434] btn-tactile"
        >
          Try Again
        </button>
      </div>
    </div>
  );
}
