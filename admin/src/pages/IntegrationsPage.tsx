import { doc, getDoc, serverTimestamp, setDoc } from 'firebase/firestore';
import {
  CheckCircle2,
  Cloud,
  Database,
  Mail,
  MessageSquare,
  RefreshCw,
  ShieldCheck,
  XCircle,
} from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { ConfirmModal, ErrorBanner, LoadingSkeleton } from '../components/States';
import { useI18n } from '../context/I18nContext';
import { apiRequest } from '../lib/api';
import { getClientDb } from '../lib/firebase';
import type { HealthResponse, IntegrationsSettings } from '../types';

function ServiceChip({
  status,
}: {
  status: 'connected' | 'not_configured' | 'error';
}) {
  if (status === 'connected') {
    return (
      <span className="inline-flex items-center gap-1 rounded-full bg-success-tint px-2.5 py-1 text-xs font-semibold text-success">
        <CheckCircle2 className="h-3.5 w-3.5" strokeWidth={1.75} />
        Connected
      </span>
    );
  }
  if (status === 'error') {
    return (
      <span className="inline-flex items-center gap-1 rounded-full bg-error-tint px-2.5 py-1 text-xs font-semibold text-error">
        <XCircle className="h-3.5 w-3.5" strokeWidth={1.75} />
        Error
      </span>
    );
  }
  return (
    <span className="inline-flex items-center gap-1 rounded-full bg-warning-tint px-2.5 py-1 text-xs font-semibold text-warning">
      Not configured
    </span>
  );
}

export function IntegrationsPage() {
  const { t } = useI18n();
  const [loading, setLoading] = useState(true);
  const [health, setHealth] = useState<HealthResponse | null>(null);
  const [healthError, setHealthError] = useState<string | null>(null);

  const [cloudName, setCloudName] = useState('');
  const [cloudPresets, setCloudPresets] = useState('signed-upload');

  const [ejsServiceId, setEjsServiceId] = useState('');
  const [ejsTemplateId, setEjsTemplateId] = useState('');
  const [ejsPublicKey, setEjsPublicKey] = useState('');
  const [ejsDailyCap, setEjsDailyCap] = useState(20);
  const [ejsHasPrivateKey, setEjsHasPrivateKey] = useState(false);
  const [ejsPrivateKeyInput, setEjsPrivateKeyInput] = useState('');
  const [testEmailAddr, setTestEmailAddr] = useState('');

  const [waBaseUrl, setWaBaseUrl] = useState('');
  const [waRequestMode, setWaRequestMode] = useState<'message' | 'botkeep_otp'>('message');
  const [waPath, setWaPath] = useState('/send-message');
  const [waAuthHeader, setWaAuthHeader] = useState('Authorization');
  const [waSender, setWaSender] = useState('+923000000000');
  const [waTemplate, setWaTemplate] = useState(
    'Your HOMIGO CARE verification code is {{code}}. Valid for 5 minutes.',
  );
  const [waSendInDemo, setWaSendInDemo] = useState(false);
  const [waHasToken, setWaHasToken] = useState(false);
  const [waTokenInput, setWaTokenInput] = useState('');
  const [testWaPhone, setTestWaPhone] = useState('0300-1234567');

  const [demoMode, setDemoMode] = useState(true);
  const [demoPhonesText, setDemoPhonesText] = useState(
    '0300-1234567, 0301-7654321, 0302-1112223',
  );

  const [busyKey, setBusyKey] = useState<string | null>(null);
  const [resetOpen, setResetOpen] = useState(false);

  const loadAll = useCallback(async () => {
    setLoading(true);
    const db = getClientDb();
    try {
      const [healthRes, intSnap, appSnap] = await Promise.all([
        apiRequest<HealthResponse>('/api/health').catch((err) => {
          setHealthError(
            err instanceof Error ? err.message : 'Health endpoint unreachable',
          );
          return null;
        }),
        db ? getDoc(doc(db, 'settings', 'integrations')) : Promise.resolve(null),
        db ? getDoc(doc(db, 'settings', 'app')) : Promise.resolve(null),
      ]);

      if (healthRes) {
        setHealth(healthRes);
        setHealthError(null);
      }

      if (intSnap?.exists()) {
        const d = intSnap.data() as Partial<IntegrationsSettings>;
        setCloudName(d.cloudinary?.cloudName || '');
        setCloudPresets(d.cloudinary?.presets || 'signed-upload');
        setEjsServiceId(d.emailjs?.serviceId || '');
        setEjsTemplateId(d.emailjs?.templateId || '');
        setEjsPublicKey(d.emailjs?.publicKey || '');
        setEjsDailyCap(d.emailjs?.dailyCap ?? 20);
        setEjsHasPrivateKey(Boolean(d.emailjs?.hasPrivateKey));
        setWaBaseUrl(d.whatsapp?.baseUrl || '');
        setWaRequestMode(d.whatsapp?.requestMode || 'message');
        setWaPath(d.whatsapp?.path || '/send-message');
        setWaAuthHeader(d.whatsapp?.authHeader || 'Authorization');
        setWaSender(d.whatsapp?.senderNumber || '+923000000000');
        setWaTemplate(
          d.whatsapp?.template ||
            'Your HOMIGO CARE verification code is {{code}}. Valid for 5 minutes.',
        );
        setWaSendInDemo(Boolean(d.whatsapp?.sendWhatsappInDemo));
        setWaHasToken(Boolean(d.whatsapp?.hasToken));
      }

      if (appSnap?.exists()) {
        const app = appSnap.data();
        setDemoMode(app.demoMode !== false);
        if (Array.isArray(app.demoPhones)) {
          setDemoPhonesText(app.demoPhones.join(', '));
        }
      }
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadAll();
  }, [loadAll]);

  const handleBootstrap = async (seed: boolean, reset = false, confirm?: string) => {
    setBusyKey(reset ? 'reset' : seed ? 'seed' : 'init');
    try {
      await apiRequest('/api/bootstrap', {
        method: 'POST',
        body: { seed, reset, confirm },
      });
      toast.success(
        reset
          ? 'Demo data reset & re-seeded.'
          : seed
            ? 'System initialized & demo data seeded.'
            : 'System initialized.',
      );
      setResetOpen(false);
      await loadAll();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Bootstrap failed');
    } finally {
      setBusyKey(null);
    }
  };

  const handleSaveIntegrations = async () => {
    const db = getClientDb();
    if (!db) return;
    setBusyKey('save_int');
    try {
      await setDoc(
        doc(db, 'settings', 'integrations'),
        {
          cloudinary: { cloudName: cloudName.trim(), presets: cloudPresets.trim() },
          emailjs: {
            serviceId: ejsServiceId.trim(),
            templateId: ejsTemplateId.trim(),
            publicKey: ejsPublicKey.trim(),
            dailyCap: Number(ejsDailyCap) || 20,
          },
          whatsapp: {
            baseUrl: waBaseUrl.trim(),
            requestMode: waRequestMode,
            path: waPath.trim() || '/send-message',
            authHeader: waAuthHeader.trim() || 'Authorization',
            senderNumber: waSender.trim(),
            template: waTemplate.trim(),
            sendWhatsappInDemo: waSendInDemo,
          },
          updatedAt: serverTimestamp(),
        },
        { merge: true },
      );

      if (ejsPrivateKeyInput.trim() || waTokenInput.trim()) {
        await apiRequest('/api/admin/secrets', {
          method: 'POST',
          body: {
            ...(ejsPrivateKeyInput.trim()
              ? { emailjsPrivateKey: ejsPrivateKeyInput.trim() }
              : {}),
            ...(waTokenInput.trim() ? { whatsappToken: waTokenInput.trim() } : {}),
          },
        });
        if (ejsPrivateKeyInput.trim()) {
          setEjsHasPrivateKey(true);
          setEjsPrivateKeyInput('');
        }
        if (waTokenInput.trim()) {
          setWaHasToken(true);
          setWaTokenInput('');
        }
      }

      const phones = demoPhonesText
        .split(',')
        .map((p) => p.trim())
        .filter(Boolean);
      await setDoc(
        doc(db, 'settings', 'app'),
        { demoMode, demoPhones: phones, updatedAt: serverTimestamp() },
        { merge: true },
      );

      toast.success('Integrations saved.');
      await loadAll();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save');
    } finally {
      setBusyKey(null);
    }
  };

  const handleTestCloudinaryUploadSign = async () => {
    setBusyKey('test_cloud');
    try {
      const signed = await apiRequest<{
        cloudName: string;
        folder: string;
        publicId: string;
      }>('/api/upload/sign', {
        method: 'POST',
        body: { purpose: 'photo' },
      });
      toast.success(
        `Cloudinary signature OK (${signed.cloudName} -> ${signed.folder}/${signed.publicId})`,
      );
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Cloudinary sign test failed');
    } finally {
      setBusyKey(null);
    }
  };

  const handleTestEmail = async () => {
    setBusyKey('test_email');
    try {
      await apiRequest('/api/admin/test-email', {
        method: 'POST',
        body: { toEmail: testEmailAddr },
      });
      toast.success('Test email dispatched via EmailJS.');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Test email failed');
    } finally {
      setBusyKey(null);
    }
  };

  const handleTestWhatsApp = async () => {
    setBusyKey('test_wa');
    try {
      await apiRequest('/api/admin/test-whatsapp', {
        method: 'POST',
        body: { phone: testWaPhone },
      });
      toast.success(`Test WhatsApp message sent to ${testWaPhone}.`);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Test WhatsApp failed');
    } finally {
      setBusyKey(null);
    }
  };

  return (
    <AdminLayout title={t('navIntegrations')}>
      <div className="space-y-6">
        {healthError ? (
          <ErrorBanner message={healthError} onRetry={() => void loadAll()} />
        ) : null}

        {loading ? (
          <LoadingSkeleton rows={5} />
        ) : (
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
            {/* 1. Firebase Card */}
            <section className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <Database className="h-5 w-5 text-primary" strokeWidth={1.75} />
                  <h2 className="text-base font-bold text-ink">Firebase (Spark)</h2>
                </div>
                <ServiceChip
                  status={health?.services.firestore.status ?? 'not_configured'}
                />
              </div>
              <p className="text-xs text-slate">
                Project ID:{' '}
                <code>{import.meta.env.VITE_FIREBASE_PROJECT_ID || 'Not set'}</code> ·{' '}
                {health?.services.rtdb.detail || 'RTDB status unknown'}
              </p>
              <div className="flex flex-wrap gap-2.5 pt-2">
                <button
                  type="button"
                  disabled={busyKey !== null}
                  onClick={() => void handleBootstrap(false)}
                  className="h-10 rounded-pill bg-primary px-4 text-xs font-semibold text-white hover:bg-primary-pressed disabled:opacity-50"
                >
                  {busyKey === 'init' ? 'Initializing...' : t('initializeSystem')}
                </button>
                <button
                  type="button"
                  disabled={busyKey !== null}
                  onClick={() => void handleBootstrap(true)}
                  className="h-10 rounded-pill border border-primary bg-surface px-4 text-xs font-semibold text-primary hover:bg-teal-tint disabled:opacity-50"
                >
                  {busyKey === 'seed' ? 'Seeding...' : t('loadDemoData')}
                </button>
                <button
                  type="button"
                  disabled={busyKey !== null}
                  onClick={() => setResetOpen(true)}
                  className="h-10 rounded-pill border border-error/60 bg-surface px-4 text-xs font-semibold text-error hover:bg-error-tint disabled:opacity-50"
                >
                  {t('resetDemoData')}
                </button>
              </div>
            </section>

            {/* 2. Cloudinary Card */}
            <section className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <Cloud className="h-5 w-5 text-primary" strokeWidth={1.75} />
                  <h2 className="text-base font-bold text-ink">Cloudinary</h2>
                </div>
                <ServiceChip
                  status={health?.services.cloudinary.status ?? 'not_configured'}
                />
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div>
                  <label className="mb-1 block text-xs font-semibold text-ink">
                    Cloud Name
                  </label>
                  <input
                    type="text"
                    value={cloudName}
                    onChange={(e) => setCloudName(e.target.value)}
                    placeholder="your-cloud-name"
                    className="h-10 w-full rounded-input border border-line px-3 text-sm"
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold text-ink">
                    Upload Mode / Presets
                  </label>
                  <input
                    type="text"
                    value={cloudPresets}
                    onChange={(e) => setCloudPresets(e.target.value)}
                    className="h-10 w-full rounded-input border border-line px-3 text-sm"
                  />
                </div>
              </div>
              <button
                type="button"
                disabled={busyKey !== null}
                onClick={() => void handleTestCloudinaryUploadSign()}
                className="h-10 rounded-pill border border-primary bg-surface px-4 text-xs font-semibold text-primary hover:bg-teal-tint"
              >
                Test upload signature
              </button>
            </section>

            {/* 3. EmailJS Card */}
            <section className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <Mail className="h-5 w-5 text-primary" strokeWidth={1.75} />
                  <h2 className="text-base font-bold text-ink">EmailJS</h2>
                </div>
                <ServiceChip
                  status={health?.services.emailjs.status ?? 'not_configured'}
                />
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <input
                  type="text"
                  value={ejsServiceId}
                  onChange={(e) => setEjsServiceId(e.target.value)}
                  placeholder="Service ID"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
                <input
                  type="text"
                  value={ejsTemplateId}
                  onChange={(e) => setEjsTemplateId(e.target.value)}
                  placeholder="Template ID"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
                <input
                  type="text"
                  value={ejsPublicKey}
                  onChange={(e) => setEjsPublicKey(e.target.value)}
                  placeholder="Public Key"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
                <input
                  type="number"
                  value={ejsDailyCap}
                  onChange={(e) => setEjsDailyCap(Number(e.target.value))}
                  placeholder="Daily cap"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold text-ink">
                  Private Key (write-only){' '}
                  {ejsHasPrivateKey ? (
                    <span className="text-success">••••• saved</span>
                  ) : null}
                </label>
                <input
                  type="password"
                  value={ejsPrivateKeyInput}
                  onChange={(e) => setEjsPrivateKeyInput(e.target.value)}
                  placeholder={ejsHasPrivateKey ? 'Replace saved private key' : 'Enter private key'}
                  className="h-10 w-full rounded-input border border-line px-3 text-sm"
                />
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <input
                  type="email"
                  value={testEmailAddr}
                  onChange={(e) => setTestEmailAddr(e.target.value)}
                  placeholder="test-recipient@example.com"
                  className="h-10 flex-1 rounded-input border border-line px-3 text-sm"
                />
                <button
                  type="button"
                  disabled={busyKey !== null}
                  onClick={() => void handleTestEmail()}
                  className="h-10 rounded-pill border border-primary px-4 text-xs font-semibold text-primary hover:bg-teal-tint"
                >
                  Send test email
                </button>
              </div>
            </section>

            {/* 4. WhatsApp OTP Server Card */}
            <section className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <MessageSquare className="h-5 w-5 text-primary" strokeWidth={1.75} />
                  <h2 className="text-base font-bold text-ink">WhatsApp OTP Server</h2>
                </div>
                <ServiceChip
                  status={health?.services.whatsapp.status ?? 'not_configured'}
                />
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <input
                  type="text"
                  value={waBaseUrl}
                  onChange={(e) => setWaBaseUrl(e.target.value)}
                  placeholder="Base URL"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
                <select
                  value={waRequestMode}
                  onChange={(e) => {
                    const mode = e.target.value as 'message' | 'botkeep_otp';
                    setWaRequestMode(mode);
                    if (mode === 'botkeep_otp') {
                      setWaBaseUrl('https://whatsapp-otp.bot-keep.xyz');
                      setWaPath('/api/v1/send-otp');
                      setWaAuthHeader('x-api-key');
                    } else {
                      setWaPath('/send-message');
                      setWaAuthHeader('Authorization');
                    }
                  }}
                  className="h-10 rounded-input border border-line px-3 text-sm"
                >
                  <option value="message">Generic message endpoint</option>
                  <option value="botkeep_otp">Bot-Keep OTP API</option>
                </select>
                <input
                  type="text"
                  value={waPath}
                  onChange={(e) => setWaPath(e.target.value)}
                  placeholder="Endpoint path (/send-message)"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
                <input
                  type="text"
                  value={waAuthHeader}
                  onChange={(e) => setWaAuthHeader(e.target.value)}
                  placeholder="Auth header (Authorization)"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
                <input
                  type="text"
                  value={waSender}
                  onChange={(e) => setWaSender(e.target.value)}
                  placeholder="Sender number"
                  className="h-10 rounded-input border border-line px-3 text-sm"
                />
              </div>
              <input
                type="text"
                value={waTemplate}
                onChange={(e) => setWaTemplate(e.target.value)}
                placeholder="Message template with {{code}}"
                className="h-10 w-full rounded-input border border-line px-3 text-sm"
              />
              {waRequestMode === 'botkeep_otp' ? (
                <p className="text-xs text-warning">
                  Bot-Keep accepts only <code>{'{ number }'}</code> and sends its own OTP. Its verification response or endpoint is still required before turning off Demo Mode.
                </p>
              ) : null}
              <div>
                <label className="mb-1 block text-xs font-semibold text-ink">
                  WhatsApp Token (write-only){' '}
                  {waHasToken ? <span className="text-success">••••• saved</span> : null}
                </label>
                <input
                  type="password"
                  value={waTokenInput}
                  onChange={(e) => setWaTokenInput(e.target.value)}
                  placeholder={waHasToken ? 'Replace saved token' : 'Enter server token'}
                  className="h-10 w-full rounded-input border border-line px-3 text-sm"
                />
              </div>
              <label className="flex items-center gap-2 text-xs font-medium text-ink">
                <input
                  type="checkbox"
                  checked={waSendInDemo}
                  onChange={(e) => setWaSendInDemo(e.target.checked)}
                  className="h-4 w-4 accent-primary"
                />
                Send WhatsApp even while Demo Mode is ON
              </label>
              <div className="flex flex-wrap items-center gap-2">
                <input
                  type="text"
                  value={testWaPhone}
                  onChange={(e) => setTestWaPhone(e.target.value)}
                  placeholder="03XX-XXXXXXX"
                  className="h-10 flex-1 rounded-input border border-line px-3 text-sm"
                />
                <button
                  type="button"
                  disabled={busyKey !== null}
                  onClick={() => void handleTestWhatsApp()}
                  className="h-10 rounded-pill border border-primary px-4 text-xs font-semibold text-primary hover:bg-teal-tint"
                >
                  Send test message
                </button>
              </div>
            </section>

            {/* 5. OTP Mode & Whitelist */}
            <section className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4">
              <div className="flex items-center gap-2.5">
                <ShieldCheck className="h-5 w-5 text-primary" strokeWidth={1.75} />
                <h2 className="text-base font-bold text-ink">OTP Mode & Demo Whitelist</h2>
              </div>
              <label className="flex items-center justify-between rounded-input border border-line p-3.5 text-sm">
                <div>
                  <p className="font-semibold text-ink">Demo Mode (OTP 123456)</p>
                  <p className="text-xs text-slate">
                    Turn OFF for live WhatsApp OTP; whitelisted numbers still accept 123456.
                  </p>
                </div>
                <input
                  type="checkbox"
                  checked={demoMode}
                  onChange={(e) => setDemoMode(e.target.checked)}
                  className="h-5 w-5 accent-primary"
                />
              </label>
              <div>
                <label className="mb-1 block text-xs font-semibold text-ink">
                  Whitelisted Demo Phones (comma-separated)
                </label>
                <input
                  type="text"
                  value={demoPhonesText}
                  onChange={(e) => setDemoPhonesText(e.target.value)}
                  className="h-10 w-full rounded-input border border-line px-3 text-sm"
                />
              </div>
              <button
                type="button"
                disabled={busyKey !== null}
                onClick={() => void handleSaveIntegrations()}
                className="h-11 rounded-pill bg-primary px-6 text-sm font-semibold text-white hover:bg-primary-pressed disabled:opacity-50"
              >
                {busyKey === 'save_int' ? 'Saving...' : 'Save Integration Settings'}
              </button>
            </section>

            {/* 6. Deploy Health Checklist */}
            <section className="rounded-card border border-line bg-surface p-6 shadow-hc-sm space-y-4">
              <div className="flex items-center justify-between">
                <h2 className="text-base font-bold text-ink">
                  Deploy Checklist (<code>/api/health</code>)
                </h2>
                <button
                  type="button"
                  onClick={() => void loadAll()}
                  className="inline-flex h-9 items-center gap-1.5 rounded-pill border border-line px-3 text-xs font-semibold text-slate hover:bg-bg"
                >
                  <RefreshCw className="h-3.5 w-3.5" strokeWidth={1.75} />
                  Refresh
                </button>
              </div>
              <ul className="space-y-2.5">
                {(health?.checklist ?? []).map((item) => (
                  <li
                    key={item.key}
                    className="flex items-start justify-between gap-3 rounded-input border border-line bg-bg/50 px-3.5 py-2.5 text-sm"
                  >
                    <div className="flex items-start gap-2.5">
                      {item.ok ? (
                        <CheckCircle2
                          className="mt-0.5 h-4 w-4 shrink-0 text-success"
                          strokeWidth={1.75}
                        />
                      ) : (
                        <XCircle
                          className="mt-0.5 h-4 w-4 shrink-0 text-error"
                          strokeWidth={1.75}
                        />
                      )}
                      <div>
                        <p className="font-semibold text-ink">{item.label}</p>
                        <p className="text-xs text-slate">{item.detail}</p>
                      </div>
                    </div>
                  </li>
                ))}
              </ul>
            </section>
          </div>
        )}
      </div>

      <ConfirmModal
        open={resetOpen}
        title="Reset & Re-seed Demo Data?"
        description="This clears existing demo collections (professionals, patients, appointments, slotLocks, reviews, notifications) and reloads fresh seed data."
        confirmLabel="Reset Demo Data"
        destructive
        requireTypedText="RESET"
        busy={busyKey === 'reset'}
        onClose={() => setResetOpen(false)}
        onConfirm={() => void handleBootstrap(true, true, 'RESET')}
      />
    </AdminLayout>
  );
}
