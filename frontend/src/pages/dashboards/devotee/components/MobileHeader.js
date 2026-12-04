import React from 'react';
import { ArrowLeft } from 'lucide-react';
import NotificationBell from '../../../../components/NotificationBell';

// Mobile Header with Back Button
export function MobileHeader({ title, onBack, rightElement }) {
  return (
    <div className="sticky top-0 z-40 bg-canvas/85 backdrop-blur-xl px-3 py-2.5 flex items-center justify-between md:hidden">
      <button 
        onClick={onBack}
        className="flex h-10 w-10 items-center justify-center rounded-full bg-white text-ink shadow-soft active:scale-95 transition-transform"
        data-testid="mobile-back-btn"
        aria-label="Back"
      >
        <ArrowLeft className="w-5 h-5" />
      </button>
      <h2 className="font-cinzel text-lg font-bold text-ink absolute left-1/2 -translate-x-1/2 truncate max-w-[60%]">
        {title}
      </h2>
      <div className="flex items-center gap-1">
        <NotificationBell />
        {rightElement && <div>{rightElement}</div>}
      </div>
    </div>
  );
}
