import type { ColumnDef } from '@tanstack/react-table';
import { collection, limit, onSnapshot, orderBy, query, where } from 'firebase/firestore';
import { Check, Eye, X } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { DataTable } from '../components/DataTable';
import { ConfirmModal, ErrorBanner } from '../components/States';
import { StatusPill } from '../components/StatusPill';
import { useI18n } from '../context/I18nContext';
import { apiRequest } from '../lib/api';
import { getClientDb } from '../lib/firebase';
import { formatTimestamp } from '../lib/helpers';
import { CITIES, type Professional } from '../types';

const REJECT_REASONS = [
  'Incomplete Info',
  'Invalid Photo',
  'Wrong Specialty',
  'Other',
] as const;

export function PendingQueuePage() {
  const { t } = useI18n();
  const [rows, setRows] = useState<Professional[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [cityFilter, setCityFilter] = useState('ALL');
  const [specialtyFilter, setSpecialtyFilter] = useState('ALL');

  const [drawerPro, setDrawerPro] = useState<Professional | null>(null);
  const [modalState, setModalState] = useState<{
    action: 'APPROVE' | 'REJECT';
    pro: Professional;
  } | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const db = getClientDb();
    if (!db) {
      setLoading(false);
      return;
    }

    const q = query(
      collection(db, 'professionals'),
      where('status', '==', 'PENDING'),
      orderBy('createdAt', 'desc'),
      limit(100),
    );

    const unsub = onSnapshot(
      q,
      (snap) => {
        setRows(
          snap.docs.map((d) => ({
            id: d.id,
            ...(d.data() as Omit<Professional, 'id'>),
          })),
        );
        setLoading(false);
        setError(null);
      },
      (err) => {
        setError(err.message);
        setLoading(false);
      },
    );

    return () => unsub();
  }, []);

  const specialties = useMemo(() => {
    return Array.from(new Set(rows.map((r) => r.specialty).filter(Boolean)));
  }, [rows]);

  const filteredRows = useMemo(() => {
    return rows.filter((r) => {
      if (cityFilter !== 'ALL' && r.city !== cityFilter) return false;
      if (specialtyFilter !== 'ALL' && r.specialty !== specialtyFilter) return false;
      return true;
    });
  }, [rows, cityFilter, specialtyFilter]);

  const handleConfirmAction = async (reason: string) => {
    if (!modalState) return;
    setBusy(true);
    try {
      await apiRequest('/api/admin/professional-status', {
        method: 'POST',
        body: {
          professionalId: modalState.pro.id,
          action: modalState.action,
          reason,
        },
      });
      toast.success(
        modalState.action === 'APPROVE'
          ? `${modalState.pro.fullName} approved & live!`
          : `${modalState.pro.fullName} rejected.`,
      );
      setModalState(null);
      setDrawerPro(null);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Action failed');
    } finally {
      setBusy(false);
    }
  };

  const columns: Array<ColumnDef<Professional, unknown>> = [
    {
      accessorKey: 'fullName',
      header: 'Professional',
      cell: ({ row }) => {
        const pro = row.original;
        return (
          <div className="flex items-center gap-3">
            <img
              src={pro.photoUrl || '/admin/homigo_logo_stacked.png'}
              alt={pro.fullName}
              className="h-11 w-11 rounded-2xl border border-line bg-bg object-cover"
            />
            <div>
              <p className="font-semibold text-ink">{pro.fullName}</p>
              <p className="text-xs text-slate">{pro.phone}</p>
            </div>
          </div>
        );
      },
    },
    { accessorKey: 'professionType', header: 'Profession' },
    { accessorKey: 'specialty', header: 'Specialty' },
    { accessorKey: 'city', header: 'City' },
    {
      accessorKey: 'createdAt',
      header: 'Submitted',
      cell: ({ row }) => (
        <span className="text-xs text-slate tabular-nums">
          {formatTimestamp(row.original.createdAt)}
        </span>
      ),
    },
    {
      accessorKey: 'status',
      header: 'Status',
      cell: ({ row }) => <StatusPill status={row.original.status} />,
    },
    {
      id: 'actions',
      header: 'Actions',
      enableSorting: false,
      cell: ({ row }) => {
        const pro = row.original;
        return (
          <div
            className="flex items-center gap-2"
            onClick={(e) => e.stopPropagation()}
          >
            <button
              type="button"
              onClick={() => setModalState({ action: 'APPROVE', pro })}
              className="inline-flex min-h-[36px] items-center gap-1 rounded-pill bg-primary px-3 text-xs font-semibold text-white hover:bg-primary-pressed"
            >
              <Check className="h-3.5 w-3.5" strokeWidth={1.75} />
              <span>{t('approve')}</span>
            </button>
            <button
              type="button"
              onClick={() => setModalState({ action: 'REJECT', pro })}
              className="inline-flex min-h-[36px] items-center gap-1 rounded-pill border border-error/50 bg-surface px-3 text-xs font-semibold text-error hover:bg-error-tint"
            >
              <X className="h-3.5 w-3.5" strokeWidth={1.75} />
              <span>{t('reject')}</span>
            </button>
            <Link
              to={`/admin/professionals/${pro.id}`}
              aria-label={`View ${pro.fullName}`}
              className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-line text-slate hover:bg-bg"
            >
              <Eye className="h-4 w-4" strokeWidth={1.75} />
            </Link>
          </div>
        );
      },
    },
  ];

  return (
    <AdminLayout title={t('navPending')}>
      <div className="space-y-5">
        {error ? <ErrorBanner message={error} /> : null}

        <DataTable
          data={filteredRows}
          columns={columns}
          loading={loading}
          emptyTitle="Pending queue is clear"
          emptyDescription="New professional registrations appear here in real time."
          onRowClick={(pro) => setDrawerPro(pro)}
          filters={
            <>
              <select
                value={cityFilter}
                onChange={(e) => setCityFilter(e.target.value)}
                aria-label="Filter by city"
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              >
                <option value="ALL">All Cities</option>
                {CITIES.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.en}
                  </option>
                ))}
              </select>
              <select
                value={specialtyFilter}
                onChange={(e) => setSpecialtyFilter(e.target.value)}
                aria-label="Filter by specialty"
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              >
                <option value="ALL">All Specialties</option>
                {specialties.map((sp) => (
                  <option key={sp} value={sp}>
                    {sp}
                  </option>
                ))}
              </select>
            </>
          }
        />
      </div>

      {/* Quick Detail Drawer */}
      {drawerPro ? (
        <div className="fixed inset-0 z-40 flex justify-end bg-ink/35 backdrop-blur-sm">
          <div className="flex h-full w-full max-w-md flex-col justify-between overflow-y-auto bg-surface p-6 shadow-hc-md">
            <div className="space-y-5">
              <div className="flex items-start justify-between">
                <h2 className="text-lg font-bold text-ink">{drawerPro.fullName}</h2>
                <button
                  type="button"
                  aria-label="Close drawer"
                  onClick={() => setDrawerPro(null)}
                  className="flex h-9 w-9 items-center justify-center rounded-full text-slate hover:bg-bg"
                >
                  <X className="h-4 w-4" strokeWidth={1.75} />
                </button>
              </div>

              <div className="flex items-center gap-4">
                <img
                  src={drawerPro.photoUrl || '/admin/homigo_logo_stacked.png'}
                  alt={drawerPro.fullName}
                  className="h-20 w-20 rounded-2xl border border-line bg-bg object-cover"
                />
                <div className="space-y-1 text-sm">
                  <StatusPill status={drawerPro.status} />
                  <p className="font-medium text-ink">
                    {drawerPro.professionType} · {drawerPro.specialty}
                  </p>
                  <p className="text-slate">
                    {drawerPro.city} · {drawerPro.experienceYears} yrs exp
                  </p>
                </div>
              </div>

              <div className="rounded-card border border-line bg-bg/60 p-4 text-sm space-y-2">
                <p><strong>Phone:</strong> {drawerPro.phone}</p>
                <p><strong>Work mode:</strong> {drawerPro.workMode}</p>
                <p><strong>Fee:</strong> {drawerPro.feePKR ? `PKR ${drawerPro.feePKR}` : 'Fee on Visit'}</p>
                <p><strong>Licence:</strong> {drawerPro.licenseNo || 'Not provided'}</p>
                <p><strong>Bio:</strong> {drawerPro.bio || '—'}</p>
              </div>

              <div>
                <Link
                  to={`/admin/professionals/${drawerPro.id}`}
                  className="text-sm font-semibold text-primary hover:underline"
                >
                  Open full profile & documents →
                </Link>
              </div>
            </div>

            <div className="mt-6 flex items-center gap-3 border-t border-line pt-4">
              <button
                type="button"
                onClick={() => setModalState({ action: 'APPROVE', pro: drawerPro })}
                className="h-12 flex-1 rounded-pill bg-primary text-sm font-semibold text-white hover:bg-primary-pressed"
              >
                {t('approve')}
              </button>
              <button
                type="button"
                onClick={() => setModalState({ action: 'REJECT', pro: drawerPro })}
                className="h-12 flex-1 rounded-pill border border-error text-sm font-semibold text-error hover:bg-error-tint"
              >
                {t('reject')}
              </button>
            </div>
          </div>
        </div>
      ) : null}

      <ConfirmModal
        open={Boolean(modalState)}
        title={
          modalState?.action === 'APPROVE'
            ? `Approve ${modalState.pro.fullName}?`
            : `Reject ${modalState?.pro.fullName}?`
        }
        description={
          modalState?.action === 'APPROVE'
            ? 'This professional will immediately appear in the Patient App directory.'
            : 'Please select or enter a mandatory rejection reason. The professional can fix and re-apply.'
        }
        confirmLabel={
          modalState?.action === 'APPROVE' ? t('approve') : t('reject')
        }
        destructive={modalState?.action === 'REJECT'}
        reasonOptions={modalState?.action === 'REJECT' ? REJECT_REASONS : undefined}
        requireReason={modalState?.action === 'REJECT'}
        busy={busy}
        onClose={() => setModalState(null)}
        onConfirm={(reason) => void handleConfirmAction(reason)}
      />
    </AdminLayout>
  );
}
