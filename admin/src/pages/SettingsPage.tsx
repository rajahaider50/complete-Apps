import {
  EmailAuthProvider,
  reauthenticateWithCredential,
  updatePassword,
  updateProfile,
} from 'firebase/auth';
import {
  addDoc,
  collection,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
} from 'firebase/firestore';
import { useEffect, useState, type FormEvent } from 'react';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { ErrorBanner, LoadingSkeleton } from '../components/States';
import { useAuth } from '../context/AuthContext';
import { useI18n } from '../context/I18nContext';
import { getClientDb } from '../lib/firebase';
import { validateAdminPassword } from '../lib/helpers';
import { DEFAULT_DISCLAIMER, type AppSettings } from '../types';

export function SettingsPage() {
  const { user } = useAuth();
  const { t } = useI18n();

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [savingApp, setSavingApp] = useState(false);

  // Admin Profile & Password
  const [adminName, setAdminName] = useState(user?.displayName || 'HOMIGO Admin');
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [savingProfile, setSavingProfile] = useState(false);

  // App Settings (settings/app)
  const [settings, setSettings] = useState<AppSettings>({
    demoMode: true,
    demoPhones: ['0300-1234567', '0301-7654321', '0302-1112223'],
    allowEarlyComplete: true,
    defaultLanguage: 'en',
    disclaimer: DEFAULT_DISCLAIMER,
    emergencyNumber: '1122',
    maintenanceMessage: '',
    notifyEmail: true,
    notifyWhatsapp: false,
  });

  useEffect(() => {
    const db = getClientDb();
    if (!db) {
      setLoading(false);
      return;
    }

    getDoc(doc(db, 'settings', 'app'))
      .then((snap) => {
        if (snap.exists()) {
          const data = snap.data() as Partial<AppSettings>;
          setSettings((prev) => ({
            ...prev,
            ...data,
            disclaimer: data.disclaimer ?? DEFAULT_DISCLAIMER,
          }));
        }
      })
      .catch((err) => setError(err instanceof Error ? err.message : 'Failed to load settings'))
      .finally(() => setLoading(false));
  }, []);

  const handleSaveAppSettings = async (e: FormEvent) => {
    e.preventDefault();
    const db = getClientDb();
    if (!db || !user) return;

    setSavingApp(true);
    try {
      await setDoc(
        doc(db, 'settings', 'app'),
        {
          ...settings,
          updatedAt: serverTimestamp(),
        },
        { merge: true },
      );
      await addDoc(collection(db, 'auditLogs'), {
        actorUid: user.uid,
        actorRole: 'admin',
        action: 'SETTINGS_UPDATED',
        targetType: 'settings',
        targetId: 'app',
        summary: `Updated settings/app (demoMode=${settings.demoMode}, emergency=${settings.emergencyNumber})`,
        meta: {
          demoMode: settings.demoMode,
          allowEarlyComplete: settings.allowEarlyComplete,
          notifyEmail: settings.notifyEmail,
          notifyWhatsapp: settings.notifyWhatsapp,
        },
        createdAt: serverTimestamp(),
      });
      toast.success(t('savedSuccess'));
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save settings');
    } finally {
      setSavingApp(false);
    }
  };

  const handleSaveProfileAndPassword = async (e: FormEvent) => {
    e.preventDefault();
    if (!user) return;
    setSavingProfile(true);
    try {
      if (adminName.trim() && adminName !== user.displayName) {
        await updateProfile(user, { displayName: adminName.trim() });
      }
      if (newPassword.trim()) {
        if (!validateAdminPassword(newPassword)) {
          toast.error(t('passwordRule'));
          setSavingProfile(false);
          return;
        }
        if (!currentPassword) {
          toast.error('Enter your current password to change password.');
          setSavingProfile(false);
          return;
        }
        const cred = EmailAuthProvider.credential(user.email || '', currentPassword);
        await reauthenticateWithCredential(user, cred);
        await updatePassword(user, newPassword);
        setCurrentPassword('');
        setNewPassword('');
      }
      toast.success('Admin profile updated.');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Profile update failed');
    } finally {
      setSavingProfile(false);
    }
  };

  return (
    <AdminLayout title={t('navSettings')}>
      <div className="mx-auto max-w-4xl space-y-6">
        {error ? <ErrorBanner message={error} /> : null}
        {loading ? (
          <LoadingSkeleton rows={4} />
        ) : (
          <>
            {/* App Settings Form */}
            <form
              onSubmit={(e) => void handleSaveAppSettings(e)}
              className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-5"
            >
              <h2 className="text-lg font-bold text-ink">
                App Configuration (<code>settings/app</code>)
              </h2>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <label className="flex items-center justify-between rounded-input border border-line p-3.5 text-sm">
                  <div>
                    <p className="font-semibold text-ink">Demo Mode</p>
                    <p className="text-xs text-slate">OTP 123456 accepted for any phone</p>
                  </div>
                  <input
                    type="checkbox"
                    checked={settings.demoMode}
                    onChange={(e) =>
                      setSettings((s) => ({ ...s, demoMode: e.target.checked }))
                    }
                    className="h-5 w-5 accent-primary"
                  />
                </label>

                <label className="flex items-center justify-between rounded-input border border-line p-3.5 text-sm">
                  <div>
                    <p className="font-semibold text-ink">Allow Early Complete</p>
                    <p className="text-xs text-slate">Complete appointments before slot date</p>
                  </div>
                  <input
                    type="checkbox"
                    checked={settings.allowEarlyComplete}
                    onChange={(e) =>
                      setSettings((s) => ({
                        ...s,
                        allowEarlyComplete: e.target.checked,
                      }))
                    }
                    className="h-5 w-5 accent-primary"
                  />
                </label>

                <label className="flex items-center justify-between rounded-input border border-line p-3.5 text-sm">
                  <div>
                    <p className="font-semibold text-ink">EmailJS Notifications</p>
                    <p className="text-xs text-slate">Send on approve/reject/booking</p>
                  </div>
                  <input
                    type="checkbox"
                    checked={settings.notifyEmail}
                    onChange={(e) =>
                      setSettings((s) => ({ ...s, notifyEmail: e.target.checked }))
                    }
                    className="h-5 w-5 accent-primary"
                  />
                </label>

                <label className="flex items-center justify-between rounded-input border border-line p-3.5 text-sm">
                  <div>
                    <p className="font-semibold text-ink">WhatsApp Booking Notices</p>
                    <p className="text-xs text-slate">Send optional WhatsApp updates</p>
                  </div>
                  <input
                    type="checkbox"
                    checked={settings.notifyWhatsapp}
                    onChange={(e) =>
                      setSettings((s) => ({
                        ...s,
                        notifyWhatsapp: e.target.checked,
                      }))
                    }
                    className="h-5 w-5 accent-primary"
                  />
                </label>
              </div>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Default Language
                  </label>
                  <select
                    value={settings.defaultLanguage}
                    onChange={(e) =>
                      setSettings((s) => ({
                        ...s,
                        defaultLanguage: e.target.value as 'en' | 'ur',
                      }))
                    }
                    className="h-11 w-full rounded-input border border-line bg-surface px-3 text-sm text-ink"
                  >
                    <option value="en">English (EN)</option>
                    <option value="ur">Urdu (UR - RTL)</option>
                  </select>
                </div>

                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Emergency Number (Call Hand-off)
                  </label>
                  <input
                    type="text"
                    value={settings.emergencyNumber}
                    onChange={(e) =>
                      setSettings((s) => ({
                        ...s,
                        emergencyNumber: e.target.value,
                      }))
                    }
                    className="h-11 w-full rounded-input border border-line bg-surface px-3 text-sm text-ink"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Prototype Disclaimer (EN)
                  </label>
                  <textarea
                    rows={3}
                    value={settings.disclaimer.en}
                    onChange={(e) =>
                      setSettings((s) => ({
                        ...s,
                        disclaimer: { ...s.disclaimer, en: e.target.value },
                      }))
                    }
                    className="w-full rounded-input border border-line p-3 text-sm text-ink"
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Prototype Disclaimer (UR)
                  </label>
                  <textarea
                    rows={3}
                    dir="rtl"
                    value={settings.disclaimer.ur}
                    onChange={(e) =>
                      setSettings((s) => ({
                        ...s,
                        disclaimer: { ...s.disclaimer, ur: e.target.value },
                      }))
                    }
                    className="w-full rounded-input border border-line p-3 text-sm text-ink font-urdu-compact"
                  />
                </div>
              </div>

              {/* Live Preview */}
              <div className="rounded-card border border-line bg-bg/70 p-4 text-xs text-slate space-y-2">
                <p className="font-semibold text-ink">Live Disclaimer Preview:</p>
                <p>{settings.disclaimer.en}</p>
                <p dir="rtl" className="font-urdu-compact text-sm leading-relaxed">
                  {settings.disclaimer.ur}
                </p>
              </div>

              <button
                type="submit"
                disabled={savingApp}
                className="h-12 rounded-pill bg-primary px-6 text-sm font-semibold text-white hover:bg-primary-pressed disabled:opacity-50"
              >
                {savingApp ? 'Saving...' : t('saveChanges')}
              </button>
            </form>

            {/* Admin Profile & Password Form */}
            <form
              onSubmit={(e) => void handleSaveProfileAndPassword(e)}
              className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4"
            >
              <h2 className="text-lg font-bold text-ink">Admin Profile & Password</h2>
              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Display Name
                  </label>
                  <input
                    type="text"
                    value={adminName}
                    onChange={(e) => setAdminName(e.target.value)}
                    className="h-11 w-full rounded-input border border-line px-3 text-sm"
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Email (Read-only)
                  </label>
                  <input
                    type="email"
                    readOnly
                    value={user?.email || ''}
                    className="h-11 w-full rounded-input border border-line bg-bg px-3 text-sm text-slate"
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    Current Password (for password change)
                  </label>
                  <input
                    type="password"
                    value={currentPassword}
                    onChange={(e) => setCurrentPassword(e.target.value)}
                    className="h-11 w-full rounded-input border border-line px-3 text-sm"
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-ink">
                    New Password ({t('passwordRule')})
                  </label>
                  <input
                    type="password"
                    value={newPassword}
                    onChange={(e) => setNewPassword(e.target.value)}
                    className="h-11 w-full rounded-input border border-line px-3 text-sm"
                  />
                </div>
              </div>
              <button
                type="submit"
                disabled={savingProfile}
                className="h-11 rounded-pill border border-primary bg-surface px-5 text-sm font-semibold text-primary hover:bg-teal-tint disabled:opacity-50"
              >
                {savingProfile ? 'Updating...' : 'Update Admin Profile'}
              </button>
            </form>
          </>
        )}
      </div>
    </AdminLayout>
  );
}
