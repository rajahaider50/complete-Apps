import type { ColumnDef } from '@tanstack/react-table';
import {
  collection,
  doc,
  limit,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  writeBatch,
} from 'firebase/firestore';
import { Download, Eye, X, XCircle } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { DataTable } from '../components/DataTable';
import { ConfirmModal, ErrorBanner } from '../components/States';
import { StatusPill } from '../components/StatusPill';
import { useAuth } from '../context/AuthContext';
import { useI18n } from '../context/I18nContext';
import { apiRequest } from '../lib/api';
import { getClientDb } from '../lib/firebase';
import { buildAppointmentsCsv, downloadCsv } from '../lib/helpers';
import type { Appointment } from '../types';

export function AppointmentsPage() {
  const { user } = useAuth();
  const { t } = useI18n();

  const [rows, setRows] = useState<Appointment[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [statusFilter, setStatusFilter] = useState('ALL');
  const [proFilter, setProFilter] = useState('ALL');
  const [dateFrom, setDateFrom] = useState('');
  const [dateTo, setDateTo] = useState('');

  const [drawerAppt, setDrawerAppt] = useState<Appointment | null>(null);
  const [cancelTarget, setCancelTarget] = useState<Appointment | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const db = getClientDb();
    if (!db) {
      setLoading(false);
      return;
    }

    const q = query(
      collection(db, 'appointments'),
      orderBy('createdAt', 'desc'),
      limit(100),
    );
    const unsub = onSnapshot(
      q,
      (snap) => {
        setRows(
          snap.docs.map((d) => ({
            id: d.id,
            ...(d.data() as Omit<Appointment, 'id'>),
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

  const professionalsList = useMemo(() => {
    return Array.from(new Set(rows.map((r) => r.professionalName).filter(Boolean)));
  }, [rows]);

  const filtered = useMemo(() => {
    return rows.filter((r) => {
      if (statusFilter !== 'ALL' && r.status !== statusFilter) return false;
      if (proFilter !== 'ALL' && r.professionalName !== proFilter) return false;
      if (dateFrom && r.date < dateFrom) return false;
      if (dateTo && r.date > dateTo) return false;
      return true;
    });
  }, [rows, statusFilter, proFilter, dateFrom, dateTo]);

  const handleCancelAppointment = async (reason: string) => {
    const db = getClientDb();
    if (!db || !cancelTarget || !user) return;
    setBusy(true);
    try {
      const batch = writeBatch(db);
      const apptRef = doc(db, 'appointments', cancelTarget.id);
      const lockId = `${cancelTarget.professionalId}_${cancelTarget.date.replace(/-/g, '')}_${cancelTarget.slotTime.replace(':', '')}`;
      const lockRef = doc(db, 'slotLocks', lockId);
      const nowIso = new Date().toISOString();

      batch.update(apptRef, {
        status: 'CANCELLED',
        cancelReason: reason,
        cancelledBy: user.uid,
        statusHistory: [
          ...(cancelTarget.statusHistory ?? []),
          { status: 'CANCELLED', at: nowIso, by: user.uid, reason },
        ],
        updatedAt: serverTimestamp(),
      });
      batch.delete(lockRef);

      // Notify both patient & professional
      batch.set(doc(collection(db, 'notifications')), {
        toUid: cancelTarget.patientId,
        toRole: 'patient',
        fromUid: user.uid,
        type: 'BOOKING_CANCELLED',
        title: { en: 'Appointment cancelled by Admin', ur: 'ایڈمن نے اپائنٹمنٹ منسوخ کر دی' },
        body: {
          en: `${cancelTarget.bookingId} (${cancelTarget.date} ${cancelTarget.slotTime}) was cancelled: ${reason}`,
          ur: `${cancelTarget.bookingId} منسوخ کر دی گئی: ${reason}`,
        },
        refType: 'appointment',
        refId: cancelTarget.id,
        read: false,
        createdAt: serverTimestamp(),
      });
      batch.set(doc(collection(db, 'notifications')), {
        toUid: cancelTarget.professionalId,
        toRole: 'professional',
        fromUid: user.uid,
        type: 'BOOKING_CANCELLED',
        title: { en: 'Appointment cancelled by Admin', ur: 'ایڈمن نے اپائنٹمنٹ منسوخ کر دی' },
        body: {
          en: `${cancelTarget.bookingId} (${cancelTarget.date} ${cancelTarget.slotTime}) was cancelled: ${reason}`,
          ur: `${cancelTarget.bookingId} منسوخ کر دی گئی: ${reason}`,
        },
        refType: 'appointment',
        refId: cancelTarget.id,
        read: false,
        createdAt: serverTimestamp(),
      });

      batch.set(doc(collection(db, 'auditLogs')), {
        actorUid: user.uid,
        actorRole: 'admin',
        action: 'APPOINTMENT_CANCELLED',
        targetType: 'appointments',
        targetId: cancelTarget.id,
        summary: `Admin cancelled ${cancelTarget.bookingId}: ${reason}`,
        meta: { slotLockDeleted: lockId },
        createdAt: serverTimestamp(),
      });

      await batch.commit();

      // Best-effort email/WhatsApp dispatch
      await apiRequest('/api/notify', {
        method: 'POST',
        body: { event: 'BOOKING_CANCELLED', refId: cancelTarget.id },
      }).catch(() => undefined);

      toast.success(`Cancelled ${cancelTarget.bookingId} and freed slot.`);
      setCancelTarget(null);
      setDrawerAppt(null);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Cancellation failed');
    } finally {
      setBusy(false);
    }
  };

  const columns: Array<ColumnDef<Appointment, unknown>> = [
    {
      accessorKey: 'bookingId',
      header: 'Booking ID',
      cell: ({ row }) => (
        <span className="font-mono text-xs font-semibold text-primary tabular-nums">
          {row.original.bookingId}
        </span>
      ),
    },
    { accessorKey: 'patientName', header: 'Patient' },
    {
      accessorKey: 'professionalName',
      header: 'Professional',
      cell: ({ row }) => (
        <div>
          <p className="font-medium text-ink">{row.original.professionalName}</p>
          <p className="text-xs text-slate">{row.original.specialty}</p>
        </div>
      ),
    },
    {
      accessorKey: 'date',
      header: 'Date / Time',
      cell: ({ row }) => (
        <span className="tabular-nums text-xs font-medium">
          {row.original.date} · {row.original.slotTime}
        </span>
      ),
    },
    {
      accessorKey: 'forWhom',
      header: 'For Whom',
      cell: ({ row }) =>
        row.original.forWhom === 'FAMILY'
          ? `Family (${row.original.familyName || 'Member'})`
          : 'Myself',
    },
    {
      accessorKey: 'status',
      header: 'Status',
      cell: ({ row }) => <StatusPill status={row.original.status} />,
    },
    {
      accessorKey: 'feePKR',
      header: 'Fee',
      cell: ({ row }) => (
        <span className="tabular-nums text-xs">
          {row.original.feePKR ? `PKR ${row.original.feePKR}` : 'Fee on Visit'}
        </span>
      ),
    },
    {
      id: 'actions',
      header: 'Actions',
      enableSorting: false,
      cell: ({ row }) => {
        const appt = row.original;
        const cancellable =
          appt.status === 'PENDING' || appt.status === 'CONFIRMED';
        return (
          <div
            className="flex items-center gap-2"
            onClick={(e) => e.stopPropagation()}
          >
            <button
              type="button"
              onClick={() => setDrawerAppt(appt)}
              aria-label={`Details for ${appt.bookingId}`}
              className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-line text-slate hover:bg-bg"
            >
              <Eye className="h-4 w-4" strokeWidth={1.75} />
            </button>
            {cancellable ? (
              <button
                type="button"
                onClick={() => setCancelTarget(appt)}
                className="inline-flex min-h-[36px] items-center gap-1 rounded-pill border border-error/50 px-3 text-xs font-semibold text-error hover:bg-error-tint"
              >
                <XCircle className="h-3.5 w-3.5" strokeWidth={1.75} />
                <span>{t('cancel')}</span>
              </button>
            ) : null}
          </div>
        );
      },
    },
  ];

  return (
    <AdminLayout title={t('navAppointments')}>
      <div className="space-y-5">
        {error ? <ErrorBanner message={error} /> : null}

        <div className="flex justify-end">
          <button
            type="button"
            onClick={() => {
              const csv = buildAppointmentsCsv(filtered);
              downloadCsv(`homigo-appointments-${new Date().toISOString().slice(0, 10)}.csv`, csv);
              toast.success('Exported CSV');
            }}
            className="inline-flex min-h-[44px] items-center gap-2 rounded-pill border border-primary bg-surface px-5 text-xs font-semibold text-primary hover:bg-teal-tint"
          >
            <Download className="h-4 w-4" strokeWidth={1.75} />
            <span>{t('exportCsv')}</span>
          </button>
        </div>

        <DataTable
          data={filtered}
          columns={columns}
          loading={loading}
          searchPlaceholder="Search booking ID, patient, or professional..."
          onRowClick={(a) => setDrawerAppt(a)}
          filters={
            <>
              <select
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
                aria-label="Filter by status"
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              >
                <option value="ALL">All Statuses</option>
                <option value="PENDING">Pending</option>
                <option value="CONFIRMED">Confirmed</option>
                <option value="COMPLETED">Completed</option>
                <option value="DECLINED">Declined</option>
                <option value="CANCELLED">Cancelled</option>
              </select>
              <select
                value={proFilter}
                onChange={(e) => setProFilter(e.target.value)}
                aria-label="Filter by professional"
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              >
                <option value="ALL">All Professionals</option>
                {professionalsList.map((name) => (
                  <option key={name} value={name}>
                    {name}
                  </option>
                ))}
              </select>
              <input
                type="date"
                aria-label="From date"
                value={dateFrom}
                onChange={(e) => setDateFrom(e.target.value)}
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              />
              <input
                type="date"
                aria-label="To date"
                value={dateTo}
                onChange={(e) => setDateTo(e.target.value)}
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              />
            </>
          }
        />
      </div>

      {/* Appointment Details Drawer */}
      {drawerAppt ? (
        <div className="fixed inset-0 z-40 flex justify-end bg-ink/35 backdrop-blur-sm">
          <div className="flex h-full w-full max-w-md flex-col justify-between overflow-y-auto bg-surface p-6 shadow-hc-md">
            <div className="space-y-5">
              <div className="flex items-start justify-between">
                <div>
                  <p className="font-mono text-xs font-bold text-primary">
                    {drawerAppt.bookingId}
                  </p>
                  <h2 className="mt-1 text-lg font-bold text-ink">
                    Appointment Details
                  </h2>
                </div>
                <button
                  type="button"
                  aria-label="Close drawer"
                  onClick={() => setDrawerAppt(null)}
                  className="flex h-9 w-9 items-center justify-center rounded-full text-slate hover:bg-bg"
                >
                  <X className="h-4 w-4" strokeWidth={1.75} />
                </button>
              </div>

              <StatusPill status={drawerAppt.status} />

              <div className="rounded-card border border-line bg-bg/50 p-4 text-sm space-y-2">
                <p><strong>Patient:</strong> {drawerAppt.patientName}</p>
                <p><strong>Professional:</strong> {drawerAppt.professionalName} ({drawerAppt.specialty})</p>
                <p><strong>When:</strong> {drawerAppt.date} at {drawerAppt.slotTime}</p>
                <p>
                  <strong>For Whom:</strong>{' '}
                  {drawerAppt.forWhom === 'FAMILY'
                    ? `Family — ${drawerAppt.familyName}`
                    : 'Myself'}
                </p>
                <p><strong>Notes:</strong> {drawerAppt.notes || '—'}</p>
                {drawerAppt.cancelReason ? (
                  <p className="text-error">
                    <strong>Cancel reason:</strong> {drawerAppt.cancelReason}
                  </p>
                ) : null}
                {drawerAppt.declineReason ? (
                  <p className="text-error">
                    <strong>Decline reason:</strong> {drawerAppt.declineReason}
                  </p>
                ) : null}
                {drawerAppt.rating ? (
                  <p>
                    <strong>Rating:</strong> {drawerAppt.rating.stars}★ — “
                    {drawerAppt.rating.comment}”
                  </p>
                ) : null}
              </div>
            </div>

            {drawerAppt.status === 'PENDING' || drawerAppt.status === 'CONFIRMED' ? (
              <button
                type="button"
                onClick={() => setCancelTarget(drawerAppt)}
                className="mt-6 h-12 w-full rounded-pill border border-error text-sm font-semibold text-error hover:bg-error-tint"
              >
                Cancel Appointment & Free Slot
              </button>
            ) : null}
          </div>
        </div>
      ) : null}

      <ConfirmModal
        open={Boolean(cancelTarget)}
        title={`Cancel ${cancelTarget?.bookingId ?? ''}?`}
        description="This cancels the appointment, frees the slot lock in the same batch, and notifies both patient and professional."
        confirmLabel="Confirm Cancel"
        destructive
        requireReason
        busy={busy}
        onClose={() => setCancelTarget(null)}
        onConfirm={(reason) => void handleCancelAppointment(reason)}
      />
    </AdminLayout>
  );
}
