/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        primary: 'var(--hc-primary)',
        'primary-pressed': 'var(--hc-primary-pressed)',
        aqua: 'var(--hc-aqua)',
        'teal-tint': 'var(--hc-teal-tint)',
        accent: 'var(--hc-accent)',
        'accent-tint': 'var(--hc-accent-tint)',
        'on-accent': 'var(--hc-on-accent)',
        star: 'var(--hc-star)',
        bg: 'var(--hc-bg)',
        surface: 'var(--hc-surface)',
        ink: 'var(--hc-ink)',
        slate: 'var(--hc-slate)',
        line: 'var(--hc-line)',
        success: 'var(--hc-success)',
        'success-tint': 'var(--hc-success-tint)',
        warning: 'var(--hc-warning)',
        'warning-tint': 'var(--hc-warning-tint)',
        error: 'var(--hc-error)',
        'error-tint': 'var(--hc-error-tint)',
      },
      fontFamily: {
        sans: ['var(--hc-font-sans)'],
        urdu: ['var(--hc-font-urdu-display)'],
        'urdu-compact': ['var(--hc-font-urdu-compact)'],
      },
      borderRadius: {
        card: 'var(--hc-radius-card)',
        input: 'var(--hc-radius-input)',
        pill: 'var(--hc-radius-button-pill)',
        sheet: 'var(--hc-radius-sheet)',
        dialog: 'var(--hc-radius-dialog)',
      },
      boxShadow: {
        'hc-sm': 'var(--hc-shadow-sm)',
        'hc-md': 'var(--hc-shadow-md)',
      },
    },
  },
  plugins: [],
};
