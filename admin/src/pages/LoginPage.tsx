import { Eye, EyeOff, Lock, Mail, ShieldAlert, X } from 'lucide-react';
import { useEffect, useState, type FormEvent } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { useI18n } from '../context/I18nContext';
import { validateAdminPassword } from '../lib/helpers';

export function LoginPage() {
  const { user, authError, isConfigured, signInAdmin, clearAuthError } = useAuth();
  const { lang, setLang, t } = useI18n();
  const navigate = useNavigate();

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [failCount, setFailCount] = useState(0);
  const [lockRemaining, setLockRemaining] = useState(0);
  const [forgotOpen, setForgotOpen] = useState(false);

  useEffect(() => {
    if (user) {
      navigate('/admin', { replace: true });
    }
  }, [user, navigate]);

  useEffect(() => {
    if (authError === 'NOT_AUTHORISED') {
      setErrorMsg(t('notAuthorised'));
    }
  }, [authError, t]);

  useEffect(() => {
    if (lockRemaining <= 0) return;
    const timer = window.setInterval(() => {
      setLockRemaining((prev) => (prev <= 1 ? 0 : prev - 1));
    }, 1000);
    return () => window.clearInterval(timer);
  }, [lockRemaining]);

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (lockRemaining > 0 || submitting) return;
    clearAuthError();
    setErrorMsg(null);

    if (!validateAdminPassword(password)) {
      setErrorMsg(t('passwordRule'));
      return;
    }

    setSubmitting(true);
    try {
      const ok = await signInAdmin(email, password);
      if (ok) {
        navigate('/admin', { replace: true });
      }
    } catch {
      const nextFails = failCount + 1;
      setFailCount(nextFails);
      if (nextFails >= 5) {
        setLockRemaining(30);
        setFailCount(0);
        setErrorMsg(t('lockedOut'));
      } else {
        setErrorMsg(t('invalidCredentials'));
      }
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="flex min-h-screen flex-col bg-bg lg:flex-row">
      {/* Left Brand Panel */}
      <div
        className="relative flex flex-col justify-between overflow-hidden px-8 py-10 text-white lg:w-5/12 lg:p-12"
        style={{ background: 'var(--hc-hero-gradient)' }}
      >
        <div className="flex items-center justify-between">
          <span className="inline-flex items-center rounded-full bg-white/15 px-3 py-1 text-xs font-semibold tracking-wide">
            {t('demoBadge')}
          </span>
          <div className="inline-flex rounded-full bg-white/15 p-0.5">
            <button
              type="button"
              onClick={() => setLang('en')}
              className={`rounded-full px-3 py-1 text-xs font-semibold ${
                lang === 'en' ? 'bg-white text-primary' : 'text-white/90'
              }`}
            >
              EN
            </button>
            <button
              type="button"
              onClick={() => setLang('ur')}
              className={`rounded-full px-3 py-1 text-xs font-semibold ${
                lang === 'ur' ? 'bg-white text-primary' : 'text-white/90'
              }`}
            >
              UR
            </button>
          </div>
        </div>

        <div className="my-10 flex flex-col items-start">
          <div className="rounded-3xl bg-white p-5 shadow-hc-md">
            <img
              src="/admin/homigo_logo_stacked.png"
              alt="HOMIGO CARE"
              className="h-28 w-auto object-contain"
            />
          </div>
          <h2 className="mt-6 text-2xl font-bold tracking-tight">
            {t('adminPortal')}
          </h2>
          <p className="mt-2 max-w-sm text-sm text-white/85">{t('tagline')}</p>
        </div>

        <p className="text-xs leading-relaxed text-white/80">{t('disclaimer')}</p>
      </div>

      {/* Right Form Card */}
      <div className="flex flex-1 items-center justify-center p-6 md:p-12">
        <div className="w-full max-w-md rounded-card border border-line bg-surface p-8 shadow-hc-md">
          <h1 className="text-2xl font-bold text-ink">{t('loginTitle')}</h1>
          <p className="mt-1.5 text-sm text-slate">{t('loginSubtitle')}</p>

          {!isConfigured ? (
            <div className="mt-5 rounded-card border border-warning/30 bg-warning-tint p-4 text-xs text-warning">
              <strong>Firebase Web Config missing:</strong> Set{' '}
              <code>VITE_FIREBASE_API_KEY</code>, <code>VITE_FIREBASE_AUTH_DOMAIN</code>,{' '}
              <code>VITE_FIREBASE_PROJECT_ID</code>, and <code>VITE_FIREBASE_APP_ID</code> in Vercel
              Environment Variables (see <code>docs/SETUP_CHECKLIST.md</code>).
            </div>
          ) : null}

          {errorMsg ? (
            <div
              role="alert"
              className="mt-5 flex items-start gap-2.5 rounded-input border border-error/25 bg-error-tint p-3.5 text-sm text-error"
            >
              <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0" strokeWidth={1.75} />
              <span>{errorMsg}</span>
            </div>
          ) : null}

          <form onSubmit={(e) => void handleSubmit(e)} className="mt-6 space-y-5">
            <div>
              <label
                htmlFor="admin-email"
                className="mb-1.5 block text-xs font-semibold text-ink"
              >
                {t('emailLabel')}
              </label>
              <div className="relative">
                <Mail
                  className="pointer-events-none absolute start-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate"
                  strokeWidth={1.75}
                />
                <input
                  id="admin-email"
                  type="email"
                  required
                  autoComplete="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="admin@homigocare.pk"
                  className="h-[52px] w-full rounded-input border border-line bg-surface ps-10 pe-4 text-sm text-ink focus:border-2 focus:border-primary focus:outline-none"
                />
              </div>
            </div>

            <div>
              <label
                htmlFor="admin-password"
                className="mb-1.5 block text-xs font-semibold text-ink"
              >
                {t('passwordLabel')}
              </label>
              <div className="relative">
                <Lock
                  className="pointer-events-none absolute start-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate"
                  strokeWidth={1.75}
                />
                <input
                  id="admin-password"
                  type={showPassword ? 'text' : 'password'}
                  required
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  className="h-[52px] w-full rounded-input border border-line bg-surface ps-10 pe-12 text-sm text-ink focus:border-2 focus:border-primary focus:outline-none"
                />
                <button
                  type="button"
                  aria-label={showPassword ? 'Hide password' : 'Show password'}
                  onClick={() => setShowPassword((prev) => !prev)}
                  className="absolute end-2 top-1/2 flex h-10 w-10 -translate-y-1/2 items-center justify-center rounded-full text-slate hover:bg-bg"
                >
                  {showPassword ? (
                    <EyeOff className="h-4 w-4" strokeWidth={1.75} />
                  ) : (
                    <Eye className="h-4 w-4" strokeWidth={1.75} />
                  )}
                </button>
              </div>
              <p className="mt-1.5 text-xs text-slate">{t('passwordRule')}</p>
            </div>

            <div className="flex items-center justify-end">
              <button
                type="button"
                onClick={() => setForgotOpen(true)}
                className="text-xs font-semibold text-primary hover:underline"
              >
                {t('forgotPassword')}
              </button>
            </div>

            <button
              type="submit"
              disabled={submitting || lockRemaining > 0 || !isConfigured}
              className="h-[52px] w-full rounded-pill bg-primary text-sm font-semibold text-white transition hover:bg-primary-pressed disabled:opacity-50"
            >
              {lockRemaining > 0
                ? `${t('signIn')} (${lockRemaining}s)`
                : submitting
                  ? 'Signing in...'
                  : t('signIn')}
            </button>
          </form>
        </div>
      </div>

      {forgotOpen ? (
        <div
          role="dialog"
          aria-modal="true"
          className="fixed inset-0 z-50 flex items-center justify-center bg-ink/40 p-4 backdrop-blur-sm"
        >
          <div className="w-full max-w-sm rounded-dialog border border-line bg-surface p-6 shadow-hc-md">
            <div className="flex items-center justify-between">
              <h3 className="text-base font-semibold text-ink">
                {t('forgotPassword')}
              </h3>
              <button
                type="button"
                aria-label="Close"
                onClick={() => setForgotOpen(false)}
                className="flex h-9 w-9 items-center justify-center rounded-full text-slate hover:bg-bg"
              >
                <X className="h-4 w-4" strokeWidth={1.75} />
              </button>
            </div>
            <p className="mt-3 text-sm text-slate">{t('forgotPasswordNote')}</p>
            <button
              type="button"
              onClick={() => setForgotOpen(false)}
              className="mt-5 h-11 w-full rounded-pill bg-primary text-sm font-semibold text-white hover:bg-primary-pressed"
            >
              Close
            </button>
          </div>
        </div>
      ) : null}
    </div>
  );
}
