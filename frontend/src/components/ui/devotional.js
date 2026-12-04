import React, { useMemo } from 'react';
import { motion, useReducedMotion } from 'framer-motion';

// Small devotional animations shared by the landing page and dashboards:
// a swaying marigold toran, swinging temple bells, rising diya embers,
// flickering diyas, drifting petals and an Om divider. Every piece stays
// still when the visitor has asked their device to reduce motion.

/** Marigold-and-mango-leaf garland that hangs across the top and sways. */
export function Toran({ strands = 11, className = '' }) {
  const still = useReducedMotion();
  return (
    <div className={`pointer-events-none flex justify-around ${className}`} aria-hidden>
      {Array.from({ length: strands }).map((_, i) => {
        const len = 4 + (i % 3 === 1 ? 3 : i % 2 ? 1 : 2);
        return (
          <motion.div
            key={i}
            className="flex origin-top flex-col items-center"
            animate={still ? undefined : { rotate: [-3, 3, -3] }}
            transition={{ duration: 3.2 + (i % 4) * 0.4, repeat: Infinity, ease: 'easeInOut', delay: i * 0.15 }}
          >
            <span className="block h-2 w-px bg-gold/60" />
            {Array.from({ length: len }).map((__, j) => (
              <span
                key={j}
                className="-mt-1 block h-3.5 w-3.5 rounded-full"
                style={{
                  background: j % 2 ? 'radial-gradient(circle at 35% 30%, #FFE08A, #FFC53D 55%, #D9530B)' : 'radial-gradient(circle at 35% 30%, #FFB25B, #FF7A1A 55%, #B23A0E)',
                  boxShadow: '0 1px 2px rgba(0,0,0,0.3)',
                }}
              />
            ))}
            <span className="mt-0.5 block h-4 w-2.5 rounded-b-full bg-[linear-gradient(180deg,#3FB86F,#1E7A45)]" />
          </motion.div>
        );
      })}
    </div>
  );
}

/** A brass temple bell on a chain that swings gently. */
export function TempleBell({ className = '', size = 46, delay = 0 }) {
  const still = useReducedMotion();
  return (
    <motion.div
      className={`pointer-events-none origin-top ${className}`}
      animate={still ? undefined : { rotate: [-9, 9, -9] }}
      transition={{ duration: 2.6, repeat: Infinity, ease: 'easeInOut', delay }}
      aria-hidden
    >
      <div className="mx-auto h-10 w-px bg-gradient-to-b from-transparent via-gold/70 to-gold" />
      <svg viewBox="0 0 60 70" style={{ width: size, height: size * 1.15 }} className="drop-shadow-[0_6px_10px_rgba(0,0,0,0.35)]">
        <defs>
          <linearGradient id="bellBrass" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0%" stopColor="#FFE08A" />
            <stop offset="45%" stopColor="#FFC53D" />
            <stop offset="100%" stopColor="#8A5A12" />
          </linearGradient>
        </defs>
        <circle cx="30" cy="6" r="5" fill="none" stroke="#FFC53D" strokeWidth="3" />
        <path d="M30 10 C16 12 12 26 12 40 L8 52 L52 52 L48 40 C48 26 44 12 30 10 Z" fill="url(#bellBrass)" />
        <rect x="6" y="50" width="48" height="6" rx="3" fill="#B7791F" />
        <motion.circle
          cx="30" cy="62" r="5" fill="#B7791F"
          animate={still ? undefined : { cx: [27, 33, 27] }}
          transition={{ duration: 2.6, repeat: Infinity, ease: 'easeInOut', delay: delay + 0.2 }}
        />
        <path d="M20 22 C22 18 26 16 29 16" stroke="rgba(255,255,255,0.7)" strokeWidth="2" fill="none" strokeLinecap="round" />
      </svg>
    </motion.div>
  );
}

/** Golden sparks drifting up, like embers from a row of diyas. */
export function Embers({ count = 22, className = '' }) {
  const still = useReducedMotion();
  const sparks = useMemo(
    () => Array.from({ length: count }).map((_, i) => ({
      left: (i * 37) % 100,
      size: 2 + ((i * 7) % 4),
      dur: 7 + ((i * 13) % 7),
      delay: (i * 0.7) % 8,
      drift: ((i % 5) - 2) * 14,
    })),
    [count],
  );
  if (still) return null;
  return (
    <div className={`pointer-events-none absolute inset-0 overflow-hidden ${className}`} aria-hidden>
      {sparks.map((p, i) => (
        <motion.span
          key={i}
          className="absolute bottom-0 rounded-full"
          style={{
            left: `${p.left}%`,
            width: p.size,
            height: p.size,
            background: 'radial-gradient(circle, #FFF3B0 0%, #FFC53D 45%, rgba(255,122,26,0) 75%)',
            boxShadow: '0 0 8px 2px rgba(255,178,91,0.55)',
          }}
          initial={{ y: 0, opacity: 0 }}
          animate={{ y: ['0vh', '-85vh'], x: [0, p.drift, -p.drift / 2], opacity: [0, 1, 0.8, 0] }}
          transition={{ duration: p.dur, repeat: Infinity, delay: p.delay, ease: 'easeOut' }}
        />
      ))}
    </div>
  );
}

/** A clay diya with a living flame. */
export function Diya({ size = 56, className = '' }) {
  const still = useReducedMotion();
  return (
    <div className={`relative inline-flex flex-col items-center ${className}`} style={{ width: size }} aria-hidden>
      <motion.span
        className="absolute rounded-full"
        style={{ width: size * 1.3, height: size * 1.3, top: -size * 0.55, background: 'radial-gradient(circle, rgba(255,197,61,0.45), transparent 65%)' }}
        animate={still ? undefined : { opacity: [0.6, 1, 0.7], scale: [0.95, 1.08, 0.97] }}
        transition={{ duration: 1.8, repeat: Infinity }}
      />
      <motion.span
        className="relative block origin-bottom"
        style={{
          width: size * 0.26,
          height: size * 0.46,
          borderRadius: '50% 50% 50% 50% / 62% 62% 38% 38%',
          background: 'radial-gradient(circle at 50% 72%, #FFFBE0 0%, #FFC53D 38%, #FF7A1A 70%, rgba(230,62,46,0) 74%)',
          filter: 'drop-shadow(0 0 6px #FFB25B)',
        }}
        animate={still ? undefined : { scaleY: [1, 1.18, 0.94, 1.08, 1], rotate: [-3, 3, -2, 2, 0] }}
        transition={{ duration: 1.4, repeat: Infinity, ease: 'easeInOut' }}
      />
      <span
        className="-mt-0.5 block rounded-b-full"
        style={{ width: size, height: size * 0.3, background: 'linear-gradient(180deg, #E07B39 0%, #A3471B 60%, #6B2A0E 100%)', boxShadow: 'inset 0 3px 0 rgba(255,220,150,0.5)' }}
      />
    </div>
  );
}

/** A few marigold and rose petals drifting down across a section. */
export function PetalDrift({ count = 10, className = '' }) {
  const still = useReducedMotion();
  const petals = useMemo(
    () => Array.from({ length: count }).map((_, i) => ({
      left: (i * 53 + 7) % 100,
      dur: 11 + ((i * 17) % 8),
      delay: (i * 1.3) % 10,
      sway: 20 + ((i * 11) % 30),
      color: ['#FF7A1A', '#FFC53D', '#E84A8A', '#FFB25B'][i % 4],
      size: 10 + ((i * 5) % 8),
    })),
    [count],
  );
  if (still) return null;
  return (
    <div className={`pointer-events-none absolute inset-0 overflow-hidden ${className}`} aria-hidden>
      {petals.map((p, i) => (
        <motion.span
          key={i}
          className="absolute -top-6 block"
          style={{ left: `${p.left}%`, width: p.size, height: p.size * 1.3, background: p.color, borderRadius: '80% 0 80% 0', opacity: 0.75 }}
          animate={{ y: ['0vh', '110vh'], x: [0, p.sway, -p.sway, 0], rotate: [0, 180, 360] }}
          transition={{ duration: p.dur, repeat: Infinity, delay: p.delay, ease: 'linear' }}
        />
      ))}
    </div>
  );
}

/** "— ॐ —" divider with a softly pulsing glow, placed between sections. */
export function OmDivider({ className = '', light = false }) {
  const still = useReducedMotion();
  return (
    <div className={`flex items-center justify-center gap-4 ${className}`} aria-hidden>
      <span className={`h-px w-16 sm:w-28 ${light ? 'bg-gradient-to-r from-transparent to-gold/70' : 'bg-gradient-to-r from-transparent to-saffron/60'}`} />
      <motion.span
        className={`text-2xl leading-none ${light ? 'text-gold' : 'text-saffron'}`}
        style={{ textShadow: '0 0 14px rgba(255,178,91,0.8)' }}
        animate={still ? undefined : { scale: [1, 1.15, 1], opacity: [0.85, 1, 0.85] }}
        transition={{ duration: 3, repeat: Infinity, ease: 'easeInOut' }}
      >
        ॐ
      </motion.span>
      <span className={`h-px w-16 sm:w-28 ${light ? 'bg-gradient-to-l from-transparent to-gold/70' : 'bg-gradient-to-l from-transparent to-saffron/60'}`} />
    </div>
  );
}
