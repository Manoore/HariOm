import React from 'react';
import { motion } from 'framer-motion';
import { ChevronRight } from 'lucide-react';
import { Embers, Diya } from './devotional';

// Building blocks shared with the Flutter app's look
// (mobile/lib/core/widgets/common.dart): gradient banners, coloured icon
// bubbles, section headers and skeletons.

export const GRADIENTS = {
  saffron: 'bg-saffron-grad',
  temple: 'bg-temple-grad',
  cosmic: 'bg-cosmic-grad',
  gold: 'bg-gold-grad',
  peacock: 'bg-[linear-gradient(135deg,#2FC2B4_0%,#0E9F9A_50%,#0B6E6A_100%)]',
};

/** Fades and lifts children in, staggered by `index`. */
export function Enter({ index = 0, className = '', children, as = 'div' }) {
  const Comp = motion[as] || motion.div;
  return (
    <Comp
      className={className}
      initial={{ opacity: 0, y: 14 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.45, delay: index * 0.06, ease: [0.2, 0.8, 0.2, 1] }}
    >
      {children}
    </Comp>
  );
}

/** Marigold banner with a glowing Om, as on the app's home screen. */
export function GreetingBanner({ title, subtitle, children, right }) {
  return (
    <div className="relative overflow-hidden rounded-[28px] bg-saffron-grad text-white shadow-[0_14px_28px_rgba(230,62,46,0.35)]">
      <div className="pointer-events-none absolute -right-8 -top-8 h-40 w-40 rounded-full bg-[radial-gradient(circle,rgba(255,255,255,0.45),transparent_70%)]" />
      <div className="pointer-events-none absolute -right-16 -bottom-24 h-64 w-64 mandala-bg animate-spin-slower" />
      <Embers count={10} />
      <Diya size={34} className="absolute bottom-3 right-8 hidden sm:inline-flex" />
      <span
        className="pointer-events-none absolute right-5 top-2 select-none text-[64px] leading-none text-white/95"
        style={{ textShadow: '0 0 12px rgba(122,16,36,0.35)' }}
        aria-hidden
      >
        ॐ
      </span>
      <div className="relative px-6 py-6 pr-28 lg:px-8 lg:py-8">
        <h1 className="font-cinzel text-2xl font-bold leading-tight lg:text-3xl">{title}</h1>
        {subtitle && <p className="mt-1.5 text-sm text-white/85 lg:text-base">{subtitle}</p>}
        {children && <div className="mt-4">{children}</div>}
      </div>
      {right && <div className="absolute bottom-4 right-5">{right}</div>}
    </div>
  );
}

/** Round, tinted icon holder. `color` is any Tailwind text colour class. */
export function IconBubble({ icon: Icon, color = 'text-saffron', size = 56, iconSize }) {
  return (
    <span className={`icon-bubble ${color}`} style={{ width: size, height: size }}>
      <Icon style={{ width: iconSize || size * 0.44, height: iconSize || size * 0.44 }} strokeWidth={2.2} />
    </span>
  );
}

/** Icon bubble with a label underneath; used for quick actions. */
export function QuickAction({ icon, label, color, onClick, testId }) {
  return (
    <button
      onClick={onClick}
      data-testid={testId}
      className="group flex flex-col items-center gap-2 rounded-2xl p-2 transition-transform active:scale-95"
    >
      <span className="transition-transform duration-200 group-hover:-translate-y-1">
        <IconBubble icon={icon} color={color} size={58} />
      </span>
      <span className="text-center text-[12.5px] font-semibold leading-tight text-ink lg:text-sm">{label}</span>
    </button>
  );
}

export function SectionHeader({ title, action, onAction, className = '' }) {
  return (
    <div className={`mb-3 mt-8 flex items-center justify-between ${className}`}>
      <h2 className="section-title">{title}</h2>
      {action && (
        <button
          onClick={onAction}
          className="flex items-center gap-0.5 text-sm font-semibold text-saffron-dark hover:text-sindoor"
        >
          {action} <ChevronRight className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}

export function Skeleton({ className = '' }) {
  return <div className={`animate-pulse rounded-[20px] bg-gradient-to-r from-cream via-white to-cream ${className}`} />;
}

/** Big gradient tile with an icon, title and caption (the app's Explore strip). */
export function GradientTile({ gradient = 'saffron', icon: Icon, title, caption, onClick }) {
  return (
    <button
      onClick={onClick}
      className={`group relative flex min-h-[118px] w-full flex-col justify-between overflow-hidden rounded-[22px] p-4 text-left text-white shadow-soft transition-all duration-300 hover:-translate-y-1 hover:shadow-lift ${GRADIENTS[gradient]}`}
    >
      <div className="pointer-events-none absolute -right-6 -top-6 h-24 w-24 rounded-full bg-white/15 transition-transform duration-500 group-hover:scale-125" />
      <span className="relative flex h-10 w-10 items-center justify-center rounded-full bg-white/20 backdrop-blur">
        <Icon className="h-5 w-5" />
      </span>
      <span className="relative">
        <span className="block font-bold">{title}</span>
        {caption && <span className="block text-xs text-white/80">{caption}</span>}
      </span>
    </button>
  );
}

export function Pill({ children, className = '' }) {
  return <span className={`chip ${className}`}>{children}</span>;
}
