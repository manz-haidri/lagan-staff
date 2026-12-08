'use client';

import { useEffect } from 'react';

/**
 * Attaches a lightweight, cursor-centered click ripple effect across all
 * interactive buttons, links, and role="button" elements.
 */
export function ClickRippleLayer() {
  useEffect(() => {
    const prefersReducedMotion =
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    if (prefersReducedMotion) return;

    const handlePointerDown = (event: PointerEvent) => {
      if (event.button !== 0) return;

      const target = event.target as HTMLElement | null;
      if (!target) return;

      const interactive = target.closest(
        'button:not(:disabled), a[href], [role="button"]:not([aria-disabled="true"]), [data-ripple="true"]'
      ) as HTMLElement | null;

      if (!interactive) return;

      const rect = interactive.getBoundingClientRect();
      const size = Math.min(Math.max(rect.width, rect.height, 44) * 1.15, 110);
      const isDarkSurface =
        interactive.classList.contains('bg-[#232323]') ||
        interactive.classList.contains('bg-[#1F1F1F]') ||
        interactive.classList.contains('bg-[#F37021]') ||
        interactive.classList.contains('hero-banner-surface');

      const ripple = document.createElement('span');
      ripple.className = 'click-ripple-circle';
      ripple.style.width = `${size}px`;
      ripple.style.height = `${size}px`;
      ripple.style.left = `${event.clientX}px`;
      ripple.style.top = `${event.clientY}px`;
      ripple.style.background = isDarkSurface
        ? 'radial-gradient(circle, rgba(255,255,255,0.45) 0%, rgba(243,112,33,0.18) 55%, transparent 72%)'
        : 'radial-gradient(circle, rgba(243,112,33,0.34) 0%, rgba(243,112,33,0.12) 55%, transparent 72%)';

      document.body.appendChild(ripple);
      window.setTimeout(() => {
        ripple.remove();
      }, 540);
    };

    document.addEventListener('pointerdown', handlePointerDown, { passive: true });
    return () => {
      document.removeEventListener('pointerdown', handlePointerDown);
    };
  }, []);

  return null;
}
