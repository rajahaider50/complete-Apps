import type { ColumnDef } from '@tanstack/react-table';
import { collection, limit, onSnapshot, orderBy, query } from 'firebase/firestore';
import { Ban, Check, Eye, Trash2 } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { DataTable } from '../components/DataTable';
import { ConfirmModal, ErrorBanner } from '../components/States';
import { StatusPill } from '../components/StatusPill';
import { useI18n } from '../context/I18nContext';
import { apiRequest } from '../lib/api';
import { getClientDb } from '../lib/firebase';
import { formatTimestamp } from '../lib/helpers';
import type { Professional } from '../types';

export function ProfessionalsPage() {
  const { t } = useI18n();
  const navigate = useNavigate();

  const [rows, setRows] = useState<Professional[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [statusFilter, setStatusFilter] = useState<string>('ALL');

  const [modalState, setModalState] = useState<{
    action: 'SUSPEND' | 'UNSUSPEND' | 'DELETE';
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
      },
      (err) => {
        setError(err.message);
        setLoading(false);
      },
    );

    return () => unsub();
  }, []);

  const filtered = useMemo(() => {
    return rows.filter((r) => {
      if (r.status === 'PENDING' || r.status === 'DRAFT' || r.status === 'DELETED') {
        return statusFilter === r.status;
      }
      if (statusFilter === 'ALL') return true;
      return r.status === statusFilter;
    });
  }, [rows, statusFilter]);

  const handleConfirm = async (reason: string) => {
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
      toast.success(`Professional ${modalState.action.toLowerCase()}ed.`);
      setModalState(null);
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
      cell: ({ row }) => (
        <div className="flex items-center gap-3">
          <img
            src={row.original.photoUrl || '/admin/homigo_logo_stacked.png'}
            alt={row.original.fullName}
            className="h-10 w-10 rounded-xl border border-line object-cover"
          />
          <div>
            <p className="font-semibold text-ink">{row.original.fullName}</p>
            <p className="text-xs text-slate">{row.original.phone}</p>
          </div>
        </div>
      ),
    },
    { accessorKey: 'professionType', header: 'Profession' },
    { accessorKey: 'specialty', header: 'Specialty' },
    { accessorKey: 'city', header: 'City' },
    {
      accessorKey: 'avgRating',
      header: 'Rating',
      cell: ({ row }) => (
        <span className="font-semibold tabular-nums">
          {row.original.avgRating}★ ({row.original.totalRatings})
        </span>
      ),
    },
    {
      accessorKey: 'createdAt',
      header: 'Joined',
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
              onClick={() => navigate(`/admin/professionals/${pro.id}`)}
              aria-label={`Inspect ${pro.fullName}`}
              className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-line text-slate hover:bg-bg"
            >
              <Eye className="h-4 w-4" strokeWidth={1.75} />
            </button>
            {pro.status === 'APPROVED' ? (
              <button
                type="button"
                onClick={() => setModalState({ action: 'SUSPEND', pro })}
                className="inline-flex min-h-[36px] items-center gap-1 rounded-pill border border-warning/50 px-3 text-xs font-semibold text-warning hover:bg-warning-tint"
              >
                <Ban className="h-3.5 w-3.5" strokeWidth={1.75} />
                <span>{t('suspend')}</span>
              </button>
            ) : null}
            {pro.status === 'SUSPENDED' ? (
              <button
                type="button"
                onClick={() => setModalState({ action: 'UNSUSPEND', pro })}
                className="inline-flex min-h-[36px] items-center gap-1 rounded-pill bg-primary px-3 text-xs font-semibold text-white hover:bg-primary-pressed"
              >
                <Check className="h-3.5 w-3.5" strokeWidth={1.75} />
                <span>{t('unsuspend')}</span>
              </button>
            ) : null}
            {pro.status !== 'DELETED' ? (
              <button
                type="button"
                onClick={() => setModalState({ action: 'DELETE', pro })}
                aria-label={`Delete ${pro.fullName}`}
                className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-error/40 text-error hover:bg-error-tint"
              >
                <Trash2 className="h-4 w-4" strokeWidth={1.75} />
              </button>
            ) : null}
          </div>
        );
      },
    },
  ];

  return (
    <AdminLayout title={t('navProfessionals')}>
      <div className="space-y-5">
        {error ? <ErrorBanner message={error} /> : null}

        <DataTable
          data={filtered}
          columns={columns}
          loading={loading}
          onRowClick={(pro) => navigate(`/admin/professionals/${pro.id}`)}
          filters={
            <select
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              aria-label="Filter by status"
              className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
            >
              <option value="ALL">Approved / Rejected / Suspended</option>
              <option value="APPROVED">Approved</option>
              <option value="REJECTED">Rejected</option>
              <option value="SUSPENDED">Suspended</option>
              <option value="DELETED">Deleted</option>
            </select>
          }
        />
      </div>

      <ConfirmModal
        open={Boolean(modalState)}
        title={`${modalState?.action ?? ''} ${modalState?.pro.fullName ?? ''}`}
        description={
          modalState?.action === 'SUSPEND'
            ? 'Hidden from patients, login blocked, open appointments flagged proUnavailable=true.'
            : modalState?.action === 'DELETE'
              ? 'Soft-deletes this professional; historical appointments remain intact.'
              : 'Restore this professional to APPROVED status.'
        }
        confirmLabel={modalState?.action || 'Confirm'}
        destructive={modalState?.action !== 'UNSUSPEND'}
        requireReason={modalState?.action === 'SUSPEND'}
        requireTypedText={modalState?.action === 'DELETE' ? 'DELETE' : undefined}
        busy={busy}
        onClose={() => setModalState(null)}
        onConfirm={(reason) => void handleConfirm(reason)}
      />
    </AdminLayout>
  );
}
