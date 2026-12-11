import {
  Activity,
  CalendarCheck2,
  ClipboardCheck,
  LayoutDashboard,
  LogOut,
  Menu,
  PlugZap,
  Settings,
  Stethoscope,
  Users,
  WifiOff,
  X,
} from 'lucide-react';
import { useEffect, useState, type ReactNode } from 'react';
import { NavLink } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { useI18n } from '../context/I18nContext';

export function AdminLayout({
  title,
  children,
}: {
  title: string;
  children: ReactNode;
}) {
  const { user, logout } = useAuth();
  const { lang, setLang, t } = useI18n();
  const [isOnline, setIsOnline] = useState(() => navigator.onLine);
  const [sidebarOpen, setSidebarOpen] = useState(false);

  useEffect(() => {
    const onUp = () => setIsOnline(true);
    const onDown = () => setIsOnline(false);
    window.addEventListener('online', onUp);
    window.addEventListener('offline', onDown);
    return () => {
      window.removeEventListener('online', onUp);
      window.removeEventListener('offline', onDown);
    };
  }, []);

  const navItems = [
    { to: '/admin', label: t('navDashboard'), icon: LayoutDashboard, end: true },
    { to: '/admin/pending', label: t('navPending'), icon: ClipboardCheck, end: false },
    { to: '/admin/professionals', label: t('navProfessionals'), icon: Stethoscope, end: false },
    { to: '/admin/patients', label: t('navPatients'), icon: Users, end: false },
    { to: '/admin/appointments', label: t('navAppointments'), icon: CalendarCheck2, end: false },
    { to: '/admin/activity', label: t('navActivity'), icon: Activity, end: false },
    { to: '/admin/integrations', label: t('navIntegrations'), icon: PlugZap, end: false },
    { to: '/admin/settings', label: t('navSettings'), icon: Settings, end: false },
  ];

  const renderNavLinks = (compactOnTablet: boolean) => (
    <nav className="flex-1 space-y-1 px-3 py-4" aria-label="Admin Navigation">
      {navItems.map((item) => {
        const Icon = item.icon;
        return (
          <NavLink
            key={item.to}
            to={item.to}
            end={item.end}
            onClick={() => setSidebarOpen(false)}
            className={({ isActive }) =>
              `flex min-h-[48px] items-center gap-3 rounded-2xl px-3.5 text-sm font-semibold transition ${
                isActive
                  ? 'bg-teal-tint text-primary'
                  : 'text-slate hover:bg-bg hover:text-ink'
              }`
            }
          >
            <Icon className="h-5 w-5 shrink-0" strokeWidth={1.75} />
            <span className={compactOnTablet ? 'md:hidden lg:inline' : ''}>
              {item.label}
            </span>
          </NavLink>
        );
      })}
    </nav>
  );

  return (
    <div className="flex min-h-screen bg-bg text-ink">
      {/* Desktop / Tablet Sidebar (260px on lg, collapsible icon rail on md) */}
      <aside className="hidden md:flex md:w-[84px] lg:w-[260px] shrink-0 flex-col border-e border-line bg-surface">
        <div className="flex h-[72px] items-center justify-center border-b border-line px-4 lg:justify-start">
          <img
            src="/admin/homigo_logo_horizontal.png"
            alt="HOMIGO CARE"
            className="hidden h-9 w-auto object-contain lg:block"
          />
          <img
            src="/admin/favicon.png"
            alt="HOMIGO CARE"
            className="h-9 w-9 object-contain lg:hidden"
          />
        </div>
        {renderNavLinks(true)}
        <div className="border-t border-line p-4 text-xs text-slate hidden lg:block">
          <span className="inline-flex items-center rounded-full bg-accent-tint px-2.5 py-1 font-semibold text-on-accent">
            {t('demoBadge')}
          </span>
        </div>
      </aside>

      {/* Mobile Drawer */}
      {sidebarOpen ? (
        <div className="fixed inset-0 z-50 flex md:hidden">
          <div
            className="fixed inset-0 bg-ink/40"
            onClick={() => setSidebarOpen(false)}
          />
          <aside className="relative z-10 flex w-[260px] flex-col bg-surface shadow-hc-md">
            <div className="flex h-[72px] items-center justify-between border-b border-line px-4">
              <img
                src="/admin/homigo_logo_horizontal.png"
                alt="HOMIGO CARE"
                className="h-8 w-auto object-contain"
              />
              <button
                type="button"
                aria-label="Close menu"
                onClick={() => setSidebarOpen(false)}
                className="flex h-10 w-10 items-center justify-center rounded-full text-slate hover:bg-bg"
              >
                <X className="h-5 w-5" strokeWidth={1.75} />
              </button>
            </div>
            {renderNavLinks(false)}
          </aside>
        </div>
      ) : null}

      {/* Main Content */}
      <div className="flex min-w-0 flex-1 flex-col">
        {!isOnline ? (
          <div className="flex items-center justify-center gap-2 bg-warning-tint px-4 py-2 text-xs font-semibold text-warning">
            <WifiOff className="h-4 w-4" strokeWidth={1.75} />
            <span>{t('offlineBanner')}</span>
          </div>
        ) : null}

        <header className="hc-glass sticky top-0 z-30 flex h-[72px] items-center justify-between border-b border-line px-4 md:px-8">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setSidebarOpen(true)}
              aria-label="Open menu"
              className="flex h-11 w-11 items-center justify-center rounded-2xl border border-line bg-surface text-ink md:hidden"
            >
              <Menu className="h-5 w-5" strokeWidth={1.75} />
            </button>
            <div>
              <h1 className="text-lg font-semibold text-ink md:text-xl">{title}</h1>
            </div>
          </div>

          <div className="flex items-center gap-3">
            {/* EN | UR segmented pill */}
            <div
              className="inline-flex rounded-full border border-line bg-surface p-0.5 shadow-hc-sm"
              role="group"
              aria-label="Language switcher"
            >
              <button
                type="button"
                onClick={() => setLang('en')}
                className={`min-h-[34px] rounded-full px-3 text-xs font-semibold transition ${
                  lang === 'en'
                    ? 'bg-primary text-white'
                    : 'text-slate hover:text-ink'
                }`}
              >
                EN
              </button>
              <button
                type="button"
                onClick={() => setLang('ur')}
                className={`min-h-[34px] rounded-full px-3 text-xs font-semibold transition ${
                  lang === 'ur'
                    ? 'bg-primary text-white'
                    : 'text-slate hover:text-ink'
                }`}
              >
                UR
              </button>
            </div>

            <span className="hidden text-sm font-medium text-slate sm:inline">
              {user?.displayName || user?.email || 'Admin'}
            </span>

            <button
              type="button"
              onClick={() => void logout()}
              className="inline-flex min-h-[42px] items-center gap-2 rounded-pill border border-line bg-surface px-4 text-xs font-semibold text-ink hover:border-primary/40 hover:bg-bg"
            >
              <LogOut className="h-4 w-4 text-slate" strokeWidth={1.75} />
              <span className="hidden sm:inline">{t('logout')}</span>
            </button>
          </div>
        </header>

        <main className="flex-1 p-5 md:p-8">{children}</main>

        <footer className="border-t border-line bg-surface px-5 py-4 text-xs text-slate md:px-8">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <p>{t('disclaimer')}</p>
            <span className="font-semibold text-primary">HOMIGO CARE · Prototype</span>
          </div>
        </footer>
      </div>
    </div>
  );
}
