/** @type {import('tailwindcss').Config} */
module.exports = {
  content: [
    "./src/**/*.{js,jsx,ts,tsx}",
    "./public/index.html"
  ],
  theme: {
    extend: {
      // Same palette as the Flutter app (mobile/lib/core/theme/app_theme.dart):
      // marigold → sindoor, deep temple maroon and gold on a warm canvas.
      colors: {
        saffron: {
          DEFAULT: '#FF7A1A',
          light: '#FFB25B',
          dark: '#D9530B',
        },
        sindoor: '#E63E2E',
        maroon: {
          DEFAULT: '#7A1024',
          light: '#A3283C',
          dark: '#3E0812',
        },
        gold: {
          DEFAULT: '#FFC53D',
          light: '#FFE08A',
          dark: '#B7791F',
        },
        lotus: '#E84A8A',
        peacock: '#0E9F9A',
        iris: '#5B4CDB',
        leaf: '#2E9E5B',
        canvas: '#FFF7F0',
        cream: '#FFF1E2',
        parchment: '#FFF7F0',
        ink: {
          DEFAULT: '#231511',
          soft: '#7A6A62',
        },
        line: '#F1E3D6',
        cosmic: {
          bg: '#1A1035',
          surface: '#2A1C52',
          text: '#F8FAFC',
          accent: '#A78BFA',
        }
      },
      borderRadius: {
        '4xl': '2rem',
      },
      boxShadow: {
        soft: '0 10px 24px rgba(217, 83, 11, 0.10), 0 2px 6px rgba(0, 0, 0, 0.04)',
        lift: '0 18px 40px rgba(217, 83, 11, 0.16), 0 4px 10px rgba(0, 0, 0, 0.05)',
        temple: '0 14px 32px rgba(122, 16, 36, 0.35)',
        cosmic: '0 14px 32px rgba(26, 16, 53, 0.45)',
      },
      fontFamily: {
        cinzel: ['Cinzel', 'serif'],
        manrope: ['Manrope', 'sans-serif'],
        rozha: ['Rozha One', 'serif'],
      },
      backgroundImage: {
        'gradient-radial': 'radial-gradient(var(--tw-gradient-stops))',
        'mandala-pattern': "url('/mandala-pattern.svg')",
        'saffron-grad': 'linear-gradient(135deg, #FFB25B 0%, #FF7A1A 45%, #E63E2E 100%)',
        'temple-grad': 'linear-gradient(135deg, #A3283C 0%, #7A1024 50%, #3E0812 100%)',
        'cosmic-grad': 'linear-gradient(135deg, #3B1F7A 0%, #1A1035 55%, #0D0820 100%)',
        'gold-grad': 'linear-gradient(135deg, #FFE08A 0%, #FFC53D 50%, #B7791F 100%)',
      },
      animation: {
        'float': 'float 6s ease-in-out infinite',
        'glow': 'glow 2s ease-in-out infinite alternate',
        'spin-slow': 'spin 8s linear infinite',
        'spin-slower': 'spin 60s linear infinite',
        'rise': 'rise 0.5s cubic-bezier(0.2, 0.8, 0.2, 1) both',
      },
      keyframes: {
        float: {
          '0%, 100%': { transform: 'translateY(0)' },
          '50%': { transform: 'translateY(-10px)' },
        },
        glow: {
          '0%': { boxShadow: '0 0 5px #FF7A1A, 0 0 10px #FF7A1A' },
          '100%': { boxShadow: '0 0 20px #FF7A1A, 0 0 30px #FFC53D' },
        },
        rise: {
          '0%': { opacity: '0', transform: 'translateY(14px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
      },
    },
  },
  plugins: [],
}
