import type { ColumnDef } from '@tanstack/react-table';
import { collection, limit, onSnapshot, orderBy, query } from 'firebase/firestore';
import { useEffect, useMemo, useState } from 'react';
import { AdminLayout } from '../components/AdminLayout';
import { DataTable } from '../components/DataTable';
import { ErrorBanner } from '../components/States';
import { useI18n } from '../context/I18nContext';
import { getClientDb } from '../lib/firebase';
import { formatTimestamp } from '../lib/helpers';
import type { AuditLog } from '../types';

export function ActivityLogPage() {
  const { t } = useI18n();
  const [rows, setRows] = useState<AuditLog[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [actionFilter, setActionFilter] = useState('ALL');
  const [dateFilter, setDateFilter] = useState('');

  useEffect(() => {
    const db = getClientDb();
    if (!db) {
      setLoading(false);
      return;
    }

    const q = query(
      collection(db, 'auditLogs'),
      orderBy('createdAt', 'desc'),
      limit(100),
    );
    const unsub = onSnapshot(
      q,
      (snap) => {
        setRows(
          snap.docs.map((d) => ({
            id: d.id,
            ...(d.data() as Omit<AuditLog, 'id'>),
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

  const actionTypes = useMemo(() => {
    return Array.from(new Set(rows.map((r) => r.action).filter(Boolean)));
  }, [rows]);

  const filtered = useMemo(() => {
    return rows.filter((r) => {
      if (actionFilter !== 'ALL' && r.action !== actionFilter) return false;
      if (dateFilter) {
        const formatted = formatTimestamp(r.createdAt);
        if (!formatted.includes(dateFilter)) {
          // Compare YYYY-MM-DD when createdAt is Timestamp
          const raw = r.createdAt as { toDate?: () => Date } | undefined;
          const iso = raw?.toDate ? raw.toDate().toISOString().slice(0, 10) : '';
          if (iso !== dateFilter) return false;
        }
      }
      return true;
    });
  }, [rows, actionFilter, dateFilter]);

  const columns: Array<ColumnDef<AuditLog, unknown>> = [
    {
      accessorKey: 'createdAt',
      header: 'Time',
      cell: ({ row }) => (
        <span className="text-xs text-slate tabular-nums">
          {formatTimestamp(row.original.createdAt)}
        </span>
      ),
    },
    {
      accessorKey: 'actorUid',
      header: 'Actor',
      cell: ({ row }) => (
        <div>
          <p className="font-mono text-xs text-ink">{row.original.actorUid}</p>
          <p className="text-[11px] uppercase text-slate">{row.original.actorRole}</p>
        </div>
      ),
    },
    {
      accessorKey: 'action',
      header: 'Action',
      cell: ({ row }) => (
        <span className="inline-flex rounded-full bg-teal-tint px-2.5 py-0.5 text-xs font-semibold text-primary">
          {row.original.action}
        </span>
      ),
    },
    {
      accessorKey: 'targetId',
      header: 'Target',
      cell: ({ row }) => (
        <span className="text-xs text-slate">
          {row.original.targetType}/{row.original.targetId}
        </span>
      ),
    },
    { accessorKey: 'summary', header: 'Summary' },
  ];

  return (
    <AdminLayout title={t('navActivity')}>
      <div className="space-y-5">
        {error ? <ErrorBanner message={error} /> : null}
        <DataTable
          data={filtered}
          columns={columns}
          loading={loading}
          searchPlaceholder="Search actor, action, target, or summary..."
          emptyTitle="No audit logs yet"
          emptyDescription="Every OTP, approval, rejection, booking, and settings action is recorded here."
          filters={
            <>
              <select
                value={actionFilter}
                onChange={(e) => setActionFilter(e.target.value)}
                aria-label="Filter by action"
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              >
                <option value="ALL">All Actions</option>
                {actionTypes.map((act) => (
                  <option key={act} value={act}>
                    {act}
                  </option>
                ))}
              </select>
              <input
                type="date"
                value={dateFilter}
                onChange={(e) => setDateFilter(e.target.value)}
                aria-label="Filter by date"
                className="h-11 rounded-input border border-line bg-surface px-3 text-sm text-ink"
              />
            </>
          }
        />
      </div>
    </AdminLayout>
  );
}
