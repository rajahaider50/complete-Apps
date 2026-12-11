import { doc, onSnapshot } from 'firebase/firestore';
import { ArrowLeft, Check, FileText, ShieldAlert, Trash2, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { ConfirmModal, EmptyState, ErrorBanner, LoadingSkeleton } from '../components/States';
import { StatusPill } from '../components/StatusPill';
import { useI18n } from '../context/I18nContext';
import { apiRequest } from '../lib/api';
import { getClientDb } from '../lib/firebase';
import { formatTimestamp } from '../lib/helpers';
import type { Professional } from '../types';

const REJECT_REASONS = [
  'Incomplete Info',
  'Invalid Photo',
  'Wrong Specialty',
  'Other',
] as const;

export function ProfessionalDetailPage() {
  const { id } = useParams<{ id: string }>();
  const navigate = useNavigate();
  const { t } = useI18n();

  const [pro, setPro] = useState<Professional | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [docPreview, setDocPreview] = useState<{
    fileName: string;
    url: string;
    note: string;
  } | null>(null);
  const [modalAction, setModalAction] = useState<
    'APPROVE' | 'REJECT' | 'SUSPEND' | 'UNSUSPEND' | 'DELETE' | null
  >(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const db = getClientDb();
    if (!db || !id) {
      setLoading(false);
      return;
    }

    const unsub = onSnapshot(
      doc(db, 'professionals', id),
      (snap) => {
        if (!snap.exists()) {
          setPro(null);
        } else {
          setPro({ id: snap.id, ...(snap.data() as Omit<Professional, 'id'>) });
        }
        setLoading(false);
      },
      (err) => {
        setError(err.message);
        setLoading(false);
      },
    );

    return () => unsub();
  }, [id]);

  const openDocument = async (publicId: string, fileName: string) => {
    try {
      const res = await apiRequest<{
        url: string;
        note: string;
      }>(`/api/admin/doc-url?publicId=${encodeURIComponent(publicId)}`);
      setDocPreview({ fileName, url: res.url, note: res.note || t('demoDocNote') });
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to fetch signed doc URL');
    }
  };

  const executeStatusAction = async (reason: string) => {
    if (!pro || !modalAction) return;
    setBusy(true);
    try {
      await apiRequest('/api/admin/professional-status', {
        method: 'POST',
        body: {
          professionalId: pro.id,
          action: modalAction,
          reason,
        },
      });
      toast.success(`Updated status (${modalAction})`);
      setModalAction(null);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Update failed');
    } finally {
      setBusy(false);
    }
  };

  return (
    <AdminLayout title={pro ? pro.fullName : 'Professional Detail'}>
      <div className="space-y-6">
        <button
          type="button"
          onClick={() => navigate(-1)}
          className="inline-flex min-h-[40px] items-center gap-2 rounded-pill border border-line bg-surface px-4 text-xs font-semibold text-ink hover:bg-bg"
        >
          <ArrowLeft className="h-4 w-4" strokeWidth={1.75} />
          <span>Back</span>
        </button>

        {error ? <ErrorBanner message={error} /> : null}
        {loading ? (
          <LoadingSkeleton rows={5} />
        ) : !pro ? (
          <EmptyState title="Professional not found" />
        ) : (
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
            {/* Profile Summary Card */}
            <div className="rounded-card border border-line bg-surface p-6 shadow-hc-sm lg:col-span-7 space-y-6">
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div className="flex items-center gap-4">
                  <img
                    src={pro.photoUrl || '/admin/homigo_logo_stacked.png'}
                    alt={pro.fullName}
                    className="h-24 w-24 rounded-2xl border border-line bg-bg object-cover"
                  />
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <h2 className="text-xl font-bold text-ink">{pro.fullName}</h2>
                      <StatusPill status={pro.status} />
                    </div>
                    <p className="mt-1 text-sm text-slate">
                      {pro.professionType} · {pro.specialty}
                    </p>
                    <p className="text-xs text-slate">
                      {pro.city} · {pro.experienceYears} years exp · Rating {pro.avgRating}★ ({pro.totalRatings})
                    </p>
                  </div>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 rounded-card border border-line bg-bg/50 p-4 text-sm sm:grid-cols-2">
                <p><strong>Phone:</strong> {pro.phone}</p>
                <p><strong>Email:</strong> {pro.email || '—'}</p>
                <p><strong>Gender / Age:</strong> {pro.gender} · {pro.age}</p>
                <p><strong>Work Mode:</strong> {pro.workMode}</p>
                <p><strong>Fee:</strong> {pro.feePKR ? `PKR ${pro.feePKR}` : 'Fee on Visit'}</p>
                <p><strong>Licence No:</strong> {pro.licenseNo || '—'}</p>
                <p><strong>Registered:</strong> {formatTimestamp(pro.createdAt)}</p>
                <p><strong>Accepting Bookings:</strong> {pro.acceptingBookings ? 'Yes' : 'Paused'}</p>
              </div>

              <div>
                <h3 className="text-sm font-semibold text-ink">Bio</h3>
                <p className="mt-1 text-sm text-slate">{pro.bio || 'No bio provided.'}</p>
              </div>

              {/* Action Bar contextual to status */}
              <div className="flex flex-wrap items-center gap-3 border-t border-line pt-4">
                {(pro.status === 'PENDING' || pro.status === 'REJECTED') ? (
                  <button
                    type="button"
                    onClick={() => setModalAction('APPROVE')}
                    className="inline-flex h-11 items-center gap-2 rounded-pill bg-primary px-5 text-sm font-semibold text-white hover:bg-primary-pressed"
                  >
                    <Check className="h-4 w-4" strokeWidth={1.75} />
                    <span>{t('approve')}</span>
                  </button>
                ) : null}
                {pro.status === 'PENDING' ? (
                  <button
                    type="button"
                    onClick={() => setModalAction('REJECT')}
                    className="inline-flex h-11 items-center gap-2 rounded-pill border border-error px-5 text-sm font-semibold text-error hover:bg-error-tint"
                  >
                    <X className="h-4 w-4" strokeWidth={1.75} />
                    <span>{t('reject')}</span>
                  </button>
                ) : null}
                {pro.status === 'APPROVED' ? (
                  <button
                    type="button"
                    onClick={() => setModalAction('SUSPEND')}
                    className="inline-flex h-11 items-center gap-2 rounded-pill border border-warning px-5 text-sm font-semibold text-warning hover:bg-warning-tint"
                  >
                    <ShieldAlert className="h-4 w-4" strokeWidth={1.75} />
                    <span>{t('suspend')}</span>
                  </button>
                ) : null}
                {pro.status === 'SUSPENDED' ? (
                  <button
                    type="button"
                    onClick={() => setModalAction('UNSUSPEND')}
                    className="inline-flex h-11 items-center gap-2 rounded-pill bg-primary px-5 text-sm font-semibold text-white hover:bg-primary-pressed"
                  >
                    <Check className="h-4 w-4" strokeWidth={1.75} />
                    <span>{t('unsuspend')}</span>
                  </button>
                ) : null}
                {pro.status !== 'DELETED' ? (
                  <button
                    type="button"
                    onClick={() => setModalAction('DELETE')}
                    className="inline-flex h-11 items-center gap-2 rounded-pill border border-error/60 px-5 text-sm font-semibold text-error hover:bg-error-tint"
                  >
                    <Trash2 className="h-4 w-4" strokeWidth={1.75} />
                    <span>{t('delete')}</span>
                  </button>
                ) : null}
              </div>
            </div>

            {/* Right column: Documents + Status History */}
            <div className="space-y-6 lg:col-span-5">
              <div className="rounded-card border border-line bg-surface p-6 shadow-hc-sm">
                <div className="flex items-center justify-between">
                  <h3 className="text-base font-semibold text-ink">Documents</h3>
                  <span className="rounded-full bg-warning-tint px-2.5 py-0.5 text-[11px] font-semibold text-warning">
                    {t('demoDocNote')}
                  </span>
                </div>
                {pro.documents.length === 0 ? (
                  <p className="mt-3 text-sm text-slate">No documents uploaded.</p>
                ) : (
                  <ul className="mt-4 space-y-2.5">
                    {pro.documents.map((docItem, idx) => (
                      <li
                        key={`${docItem.type}-${idx}`}
                        className="flex items-center justify-between rounded-input border border-line bg-bg/50 px-3.5 py-2.5 text-sm"
                      >
                        <div className="flex items-center gap-2.5 min-w-0">
                          <FileText className="h-4 w-4 shrink-0 text-primary" strokeWidth={1.75} />
                          <div className="truncate">
                            <p className="font-semibold text-ink">{docItem.type}</p>
                            <p className="truncate text-xs text-slate">{docItem.fileName}</p>
                          </div>
                        </div>
                        <button
                          type="button"
                          onClick={() =>
                            void openDocument(docItem.publicId, docItem.fileName)
                          }
                          className="shrink-0 rounded-pill border border-primary/40 bg-surface px-3 py-1 text-xs font-semibold text-primary hover:bg-teal-tint"
                        >
                          View
                        </button>
                      </li>
                    ))}
                  </ul>
                )}
              </div>

              <div className="rounded-card border border-line bg-surface p-6 shadow-hc-sm">
                <h3 className="text-base font-semibold text-ink">Status History</h3>
                <ol className="mt-4 space-y-3 border-s-2 border-line ps-4">
                  {(pro.statusHistory || []).map((entry, idx) => (
                    <li key={idx} className="text-sm">
                      <div className="flex items-center justify-between gap-2">
                        <StatusPill status={entry.status} />
                        <span className="text-xs text-slate tabular-nums">
                          {formatTimestamp(entry.at)}
                        </span>
                      </div>
                      <p className="mt-1 text-xs text-slate">
                        Actor: {entry.by}
                        {entry.reason ? ` — ${entry.reason}` : ''}
                      </p>
                    </li>
                  ))}
                </ol>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Private Signed Document Viewer Modal */}
      {docPreview ? (
        <div
          role="dialog"
          aria-modal="true"
          className="fixed inset-0 z-50 flex items-center justify-center bg-ink/50 p-4 backdrop-blur-sm"
        >
          <div className="w-full max-w-lg rounded-dialog border border-line bg-surface p-6 shadow-hc-md">
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-base font-bold text-ink">{docPreview.fileName}</h3>
                <p className="text-xs font-semibold text-warning">{docPreview.note}</p>
              </div>
              <button
                type="button"
                aria-label="Close document viewer"
                onClick={() => setDocPreview(null)}
                className="flex h-9 w-9 items-center justify-center rounded-full text-slate hover:bg-bg"
              >
                <X className="h-4 w-4" strokeWidth={1.75} />
              </button>
            </div>
            <div className="mt-4 overflow-hidden rounded-card border border-line bg-bg p-3 text-center">
              <img
                src={docPreview.url}
                alt={docPreview.fileName}
                className="mx-auto max-h-80 w-auto rounded-lg object-contain"
              />
            </div>
          </div>
        </div>
      ) : null}

      <ConfirmModal
        open={Boolean(modalAction)}
        title={`Confirm ${modalAction ?? ''}`}
        description={
          modalAction === 'SUSPEND'
            ? 'Suspending hides this professional from patients, blocks login, and flags open appointments.'
            : modalAction === 'DELETE'
              ? 'Soft-deletes this professional while preserving appointment history.'
              : 'Confirm updating this professional status.'
        }
        confirmLabel={modalAction || 'Confirm'}
        destructive={modalAction === 'REJECT' || modalAction === 'SUSPEND' || modalAction === 'DELETE'}
        reasonOptions={modalAction === 'REJECT' ? REJECT_REASONS : undefined}
        requireReason={modalAction === 'REJECT' || modalAction === 'SUSPEND'}
        requireTypedText={modalAction === 'DELETE' ? 'DELETE' : undefined}
        busy={busy}
        onClose={() => setModalAction(null)}
        onConfirm={(reason) => void executeStatusAction(reason)}
      />
    </AdminLayout>
  );
}
