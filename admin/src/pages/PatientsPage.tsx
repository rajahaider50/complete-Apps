import type { ColumnDef } from '@tanstack/react-table';
import {
  collection,
  getDocs,
  limit,
  onSnapshot,
  orderBy,
  query,
  where,
} from 'firebase/firestore';
import { Ban, Check, Eye, Trash2, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { toast } from 'sonner';
import { AdminLayout } from '../components/AdminLayout';
import { DataTable } from '../components/DataTable';
import { ConfirmModal, ErrorBanner } from '../components/States';
import { StatusPill } from '../components/StatusPill';
import { useI18n } from '../context/I18nContext';
import { apiRequest } from '../lib/api';
import { getClientDb } from '../lib/firebase';
import { formatTimestamp } from '../lib/helpers';
import type { Appointment, FamilyMember, Patient } from '../types';

export function PatientsPage() {
  const { t } = useI18n();
  const [rows, setRows] = useState<Patient[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [selectedPatient, setSelectedPatient] = useState<Patient | null>(null);
  const [familyMembers, setFamilyMembers] = useState<FamilyMember[]>([]);
  const [patientAppts, setPatientAppts] = useState<Appointment[]>([]);
  const [detailLoading, setDetailLoading] = useState(false);

  const [modalState, setModalState] = useState<{
    action: 'SUSPEND' | 'UNSUSPEND' | 'DELETE';
    patient: Patient;
  } | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const db = getClientDb();
    if (!db) {
      setLoading(false);
      return;
    }

    const q = query(collection(db, 'patients'), orderBy('createdAt', 'desc'), limit(100));
    const unsub = onSnapshot(
      q,
      (snap) => {
        setRows(
          snap.docs.map((d) => ({
            id: d.id,
            ...(d.data() as Omit<Patient, 'id'>),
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

  const openPatientDetail = async (patient: Patient) => {
    setSelectedPatient(patient);
    const db = getClientDb();
    if (!db) return;
    setDetailLoading(true);
    try {
      const [famSnap, apptSnap] = await Promise.all([
        getDocs(collection(db, 'patients', patient.id, 'familyMembers')),
        getDocs(
          query(
            collection(db, 'appointments'),
            where('patientId', '==', patient.id),
            orderBy('date', 'desc'),
            limit(25),
          ),
        ),
      ]);
      setFamilyMembers(
        famSnap.docs.map((d) => ({ id: d.id, ...(d.data() as Omit<FamilyMember, 'id'>) })),
      );
      setPatientAppts(
        apptSnap.docs.map((d) => ({ id: d.id, ...(d.data() as Omit<Appointment, 'id'>) })),
      );
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to load patient details');
    } finally {
      setDetailLoading(false);
    }
  };

  const handleConfirm = async (reason: string) => {
    if (!modalState) return;
    setBusy(true);
    try {
      await apiRequest('/api/admin/patient-status', {
        method: 'POST',
        body: {
          patientId: modalState.patient.id,
          action: modalState.action,
          reason,
        },
      });
      toast.success(`Patient ${modalState.action.toLowerCase()}ed.`);
      setModalState(null);
      setSelectedPatient(null);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Action failed');
    } finally {
      setBusy(false);
    }
  };

  const columns: Array<ColumnDef<Patient, unknown>> = [
    {
      accessorKey: 'fullName',
      header: 'Patient',
      cell: ({ row }) => (
        <div>
          <p className="font-semibold text-ink">{row.original.fullName || 'Incomplete Profile'}</p>
          <p className="text-xs text-slate">{row.original.phone}</p>
        </div>
      ),
    },
    { accessorKey: 'age', header: 'Age' },
    { accessorKey: 'gender', header: 'Gender' },
    { accessorKey: 'city', header: 'City' },
    {
      accessorKey: 'totalBookings',
      header: 'Total Bookings',
      cell: ({ row }) => (
        <span className="tabular-nums font-medium">
          {row.original.totalBookings ?? 0}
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
        const pat = row.original;
        return (
          <div
            className="flex items-center gap-2"
            onClick={(e) => e.stopPropagation()}
          >
            <button
              type="button"
              onClick={() => void openPatientDetail(pat)}
              aria-label={`View ${pat.fullName}`}
              className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-line text-slate hover:bg-bg"
            >
              <Eye className="h-4 w-4" strokeWidth={1.75} />
            </button>
            {pat.status === 'ACTIVE' ? (
              <button
                type="button"
                onClick={() => setModalState({ action: 'SUSPEND', patient: pat })}
                className="inline-flex min-h-[36px] items-center gap-1 rounded-pill border border-warning/50 px-3 text-xs font-semibold text-warning hover:bg-warning-tint"
              >
                <Ban className="h-3.5 w-3.5" strokeWidth={1.75} />
                <span>{t('suspend')}</span>
              </button>
            ) : null}
            {pat.status === 'SUSPENDED' ? (
              <button
                type="button"
                onClick={() => setModalState({ action: 'UNSUSPEND', patient: pat })}
                className="inline-flex min-h-[36px] items-center gap-1 rounded-pill bg-primary px-3 text-xs font-semibold text-white hover:bg-primary-pressed"
              >
                <Check className="h-3.5 w-3.5" strokeWidth={1.75} />
                <span>{t('unsuspend')}</span>
              </button>
            ) : null}
            {pat.status !== 'DELETED' ? (
              <button
                type="button"
                onClick={() => setModalState({ action: 'DELETE', patient: pat })}
                aria-label={`Delete ${pat.fullName}`}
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
    <AdminLayout title={t('navPatients')}>
      <div className="space-y-5">
        {error ? <ErrorBanner message={error} /> : null}
        <DataTable
          data={rows}
          columns={columns}
          loading={loading}
          searchPlaceholder="Search by patient name or phone..."
          onRowClick={(p) => void openPatientDetail(p)}
        />
      </div>

      {/* Patient Detail Drawer */}
      {selectedPatient ? (
        <div className="fixed inset-0 z-40 flex justify-end bg-ink/35 backdrop-blur-sm">
          <div className="flex h-full w-full max-w-lg flex-col overflow-y-auto bg-surface p-6 shadow-hc-md">
            <div className="flex items-start justify-between border-b border-line pb-4">
              <div>
                <h2 className="text-lg font-bold text-ink">
                  {selectedPatient.fullName || 'Patient Profile'}
                </h2>
                <p className="text-xs text-slate">{selectedPatient.phone}</p>
              </div>
              <button
                type="button"
                aria-label="Close drawer"
                onClick={() => setSelectedPatient(null)}
                className="flex h-9 w-9 items-center justify-center rounded-full text-slate hover:bg-bg"
              >
                <X className="h-4 w-4" strokeWidth={1.75} />
              </button>
            </div>

            <div className="mt-5 space-y-5">
              <div className="rounded-card border border-line bg-bg/50 p-4 text-sm space-y-1.5">
                <div className="flex items-center justify-between">
                  <strong>Status:</strong>
                  <StatusPill status={selectedPatient.status} />
                </div>
                <p><strong>Age / Gender:</strong> {selectedPatient.age} · {selectedPatient.gender}</p>
                <p><strong>City:</strong> {selectedPatient.city}</p>
                <p>
                  <strong>Emergency Contact:</strong>{' '}
                  {selectedPatient.emergencyContact
                    ? `${selectedPatient.emergencyContact.name} (${selectedPatient.emergencyContact.phone})`
                    : 'Not provided'}
                </p>
              </div>

              <div className="rounded-card border border-warning/30 bg-warning-tint/40 p-4 text-sm">
                <p className="text-xs font-bold uppercase tracking-wide text-warning">
                  Medical Notes (Admin-visible only)
                </p>
                <p className="mt-1 text-ink">
                  {selectedPatient.medicalNotes || 'No medical notes recorded.'}
                </p>
              </div>

              <div>
                <h3 className="text-sm font-semibold text-ink">Family Members</h3>
                {detailLoading ? (
                  <p className="mt-2 text-xs text-slate">Loading...</p>
                ) : familyMembers.length === 0 ? (
                  <p className="mt-2 text-xs text-slate">No saved family members.</p>
                ) : (
                  <ul className="mt-2 space-y-2">
                    {familyMembers.map((fm) => (
                      <li
                        key={fm.id}
                        className="flex items-center justify-between rounded-input border border-line px-3 py-2 text-xs"
                      >
                        <span className="font-semibold text-ink">{fm.name}</span>
                        <span className="text-slate">
                          {fm.relation} · {fm.age} yrs
                        </span>
                      </li>
                    ))}
                  </ul>
                )}
              </div>

              <div>
                <h3 className="text-sm font-semibold text-ink">Appointment History</h3>
                {detailLoading ? (
                  <p className="mt-2 text-xs text-slate">Loading...</p>
                ) : patientAppts.length === 0 ? (
                  <p className="mt-2 text-xs text-slate">No appointments yet.</p>
                ) : (
                  <ul className="mt-2 space-y-2">
                    {patientAppts.map((appt) => (
                      <li
                        key={appt.id}
                        className="flex items-center justify-between rounded-input border border-line px-3 py-2.5 text-xs"
                      >
                        <div>
                          <p className="font-semibold text-ink">
                            {appt.bookingId} · {appt.professionalName}
                          </p>
                          <p className="text-slate tabular-nums">
                            {appt.date} at {appt.slotTime}
                          </p>
                        </div>
                        <StatusPill status={appt.status} />
                      </li>
                    ))}
                  </ul>
                )}
              </div>
            </div>
          </div>
        </div>
      ) : null}

      <ConfirmModal
        open={Boolean(modalState)}
        title={`${modalState?.action ?? ''} ${modalState?.patient.fullName ?? ''}`}
        description={
          modalState?.action === 'DELETE'
            ? 'Soft-deletes this patient while preserving historical appointments.'
            : 'Confirm updating this patient status.'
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
