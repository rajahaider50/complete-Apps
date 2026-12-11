import {
  limitToLast,
  onValue,
  query as rtdbQuery,
  ref as rtdbRef,
} from 'firebase/database';
import {
  collection,
  getCountFromServer,
  limit,
  onSnapshot,
  orderBy,
  query,
  where,
} from 'firebase/firestore';
import {
  Activity,
  CalendarCheck,
  CalendarClock,
  CheckCircle2,
  Clock,
  Stethoscope,
  Users,
} from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Bar,
  BarChart,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { AdminLayout } from '../components/AdminLayout';
import { StatCard } from '../components/StatCard';
import { EmptyState, ErrorBanner, LoadingSkeleton } from '../components/States';
import { useI18n } from '../context/I18nContext';
import { getClientDb, getClientRtdb } from '../lib/firebase';
import { formatTimestamp } from '../lib/helpers';
import type { Appointment, AuditLog, LiveActivityItem, Professional } from '../types';

const DONUT_COLORS = [
  '#0D5C6A',
  '#26B3BD',
  '#F97E4E',
  '#16A34A',
  '#D97706',
  '#55666C',
];

function getKarachiDateYmd(offsetDays = 0): string {
  const now = new Date();
  const utc = now.getTime() + now.getTimezoneOffset() * 60_000;
  const karachi = new Date(utc + 5 * 3_600_000);
  karachi.setDate(karachi.getDate() + offsetDays);
  const y = karachi.getFullYear();
  const m = String(karachi.getMonth() + 1).padStart(2, '0');
  const d = String(karachi.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function DashboardPage() {
  const { t } = useI18n();
  const navigate = useNavigate();

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [counts, setCounts] = useState({
    patients: 0,
    approvedPros: 0,
    pendingPros: 0,
    totalAppts: 0,
    todayAppts: 0,
    completedAppts: 0,
  });

  const [pros, setPros] = useState<Professional[]>([]);
  const [appts, setAppts] = useState<Appointment[]>([]);
  const [liveFeed, setLiveFeed] = useState<LiveActivityItem[]>([]);
  const [recentAudits, setRecentAudits] = useState<AuditLog[]>([]);

  const loadAggregates = async () => {
    const db = getClientDb();
    if (!db) {
      setLoading(false);
      return;
    }
    try {
      setError(null);
      const todayYmd = getKarachiDateYmd(0);
      const [
        patientsSnap,
        approvedSnap,
        pendingSnap,
        totalApptsSnap,
        todayApptsSnap,
        completedSnap,
      ] = await Promise.all([
        getCountFromServer(collection(db, 'patients')),
        getCountFromServer(
          query(collection(db, 'professionals'), where('status', '==', 'APPROVED')),
        ),
        getCountFromServer(
          query(collection(db, 'professionals'), where('status', '==', 'PENDING')),
        ),
        getCountFromServer(collection(db, 'appointments')),
        getCountFromServer(
          query(collection(db, 'appointments'), where('date', '==', todayYmd)),
        ),
        getCountFromServer(
          query(collection(db, 'appointments'), where('status', '==', 'COMPLETED')),
        ),
      ]);

      setCounts({
        patients: patientsSnap.data().count,
        approvedPros: approvedSnap.data().count,
        pendingPros: pendingSnap.data().count,
        totalAppts: totalApptsSnap.data().count,
        todayAppts: todayApptsSnap.data().count,
        completedAppts: completedSnap.data().count,
      });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load dashboard');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadAggregates();
    const db = getClientDb();
    const rtdb = getClientRtdb();
    if (!db) return;

    // Live listeners so approvals & bookings update counts in real time
    const unsubPending = onSnapshot(
      query(collection(db, 'professionals'), where('status', '==', 'PENDING')),
      (snap) => {
        setCounts((prev) => ({ ...prev, pendingPros: snap.size }));
      },
    );

    const unsubApproved = onSnapshot(
      query(collection(db, 'professionals'), where('status', '==', 'APPROVED'), limit(100)),
      (snap) => {
        setCounts((prev) => ({ ...prev, approvedPros: snap.size }));
        setPros(snap.docs.map((d) => ({ id: d.id, ...(d.data() as Omit<Professional, 'id'>) })));
      },
    );

    const unsubAppts = onSnapshot(
      query(collection(db, 'appointments'), orderBy('createdAt', 'desc'), limit(100)),
      (snap) => {
        const list = snap.docs.map((d) => ({
          id: d.id,
          ...(d.data() as Omit<Appointment, 'id'>),
        }));
        setAppts(list);
        void loadAggregates();
      },
    );

    const unsubAudits = onSnapshot(
      query(collection(db, 'auditLogs'), orderBy('createdAt', 'desc'), limit(12)),
      (snap) => {
        setRecentAudits(
          snap.docs.map((d) => ({ id: d.id, ...(d.data() as Omit<AuditLog, 'id'>) })),
        );
      },
    );

    let unsubRtdb: (() => void) | undefined;
    if (rtdb) {
      const feedQ = rtdbQuery(rtdbRef(rtdb, 'liveActivity'), limitToLast(15));
      unsubRtdb = onValue(feedQ, (snap) => {
        const val = snap.val() as Record<string, { text?: string; type?: string; at?: number }> | null;
        if (!val) {
          setLiveFeed([]);
          return;
        }
        const items = Object.entries(val)
          .map(([id, item]) => ({
            id,
            text: item.text || '',
            type: item.type || 'EVENT',
            at: item.at || 0,
          }))
          .sort((a, b) => b.at - a.at);
        setLiveFeed(items);
      });
    }

    return () => {
      unsubPending();
      unsubApproved();
      unsubAppts();
      unsubAudits();
      if (unsubRtdb) unsubRtdb();
    };
  }, []);

  const last7DaysData = useMemo(() => {
    const days = Array.from({ length: 7 }).map((_, idx) => {
      const ymd = getKarachiDateYmd(idx - 6);
      return {
        date: ymd.slice(5), // MM-DD
        ymd,
        count: 0,
      };
    });
    const map = new Map(days.map((d) => [d.ymd, d]));
    for (const appt of appts) {
      const hit = map.get(appt.date);
      if (hit) hit.count += 1;
    }
    return days;
  }, [appts]);

  const specialtyData = useMemo(() => {
    const countsMap = new Map<string, number>();
    for (const pro of pros) {
      const key = pro.specialty || 'Other';
      countsMap.set(key, (countsMap.get(key) ?? 0) + 1);
    }
    return Array.from(countsMap.entries()).map(([name, value]) => ({
      name,
      value,
    }));
  }, [pros]);

  return (
    <AdminLayout title={t('navDashboard')}>
      <div className="space-y-6">
        {error ? <ErrorBanner message={error} onRetry={() => void loadAggregates()} /> : null}

        {loading ? (
          <LoadingSkeleton rows={4} />
        ) : (
          <>
            {/* 6 KPI Stat Cards */}
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
              <StatCard
                label={t('totalPatients')}
                value={counts.patients}
                icon={<Users className="h-5 w-5" strokeWidth={1.75} />}
              />
              <StatCard
                label={t('approvedPros')}
                value={counts.approvedPros}
                tone="success"
                icon={<Stethoscope className="h-5 w-5" strokeWidth={1.75} />}
              />
              <StatCard
                label={t('pendingApprovals')}
                value={counts.pendingPros}
                tone="amber"
                pulse
                onClick={() => navigate('/admin/pending')}
                icon={<Clock className="h-5 w-5" strokeWidth={1.75} />}
              />
              <StatCard
                label={t('totalAppointments')}
                value={counts.totalAppts}
                icon={<CalendarCheck className="h-5 w-5" strokeWidth={1.75} />}
              />
              <StatCard
                label={t('todaysAppointments')}
                value={counts.todayAppts}
                icon={<CalendarClock className="h-5 w-5" strokeWidth={1.75} />}
              />
              <StatCard
                label={t('completedAppointments')}
                value={counts.completedAppts}
                tone="success"
                icon={<CheckCircle2 className="h-5 w-5" strokeWidth={1.75} />}
              />
            </div>

            {/* Charts Row */}
            <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
              <div className="rounded-card border border-line bg-surface p-5 shadow-hc-sm lg:col-span-7">
                <h2 className="text-base font-semibold text-ink">
                  {t('chartApptsPerDay')}
                </h2>
                <div className="mt-4 h-64 w-full">
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={last7DaysData}>
                      <XAxis dataKey="date" stroke="#55666C" fontSize={12} />
                      <YAxis allowDecimals={false} stroke="#55666C" fontSize={12} />
                      <Tooltip />
                      <Bar dataKey="count" fill="#0D5C6A" radius={[8, 8, 0, 0]} />
                    </BarChart>
                  </ResponsiveContainer>
                </div>
              </div>

              <div className="rounded-card border border-line bg-surface p-5 shadow-hc-sm lg:col-span-5">
                <h2 className="text-base font-semibold text-ink">
                  {t('chartProsBySpecialty')}
                </h2>
                {specialtyData.length === 0 ? (
                  <div className="mt-6">
                    <EmptyState
                      title="No approved professionals yet"
                      description="Initialize & seed demo data in Integrations (A9) or approve pending applications."
                    />
                  </div>
                ) : (
                  <div className="mt-4 h-64 w-full">
                    <ResponsiveContainer width="100%" height="100%">
                      <PieChart>
                        <Pie
                          data={specialtyData}
                          dataKey="value"
                          nameKey="name"
                          innerRadius={52}
                          outerRadius={84}
                          paddingAngle={2}
                        >
                          {specialtyData.map((entry, idx) => (
                            <Cell
                              key={entry.name}
                              fill={DONUT_COLORS[idx % DONUT_COLORS.length]}
                            />
                          ))}
                        </Pie>
                        <Tooltip />
                      </PieChart>
                    </ResponsiveContainer>
                  </div>
                )}
              </div>
            </div>

            {/* Recent Activity Feed */}
            <div className="rounded-card border border-line bg-surface p-5 shadow-hc-sm">
              <div className="flex items-center justify-between">
                <h2 className="flex items-center gap-2 text-base font-semibold text-ink">
                  <Activity className="h-4 w-4 text-primary" strokeWidth={1.75} />
                  <span>{t('recentActivity')}</span>
                </h2>
                <button
                  type="button"
                  onClick={() => navigate('/admin/activity')}
                  className="text-xs font-semibold text-primary hover:underline"
                >
                  View all
                </button>
              </div>

              {liveFeed.length === 0 && recentAudits.length === 0 ? (
                <div className="mt-4">
                  <EmptyState
                    title="No recent activity yet"
                    description="Live RTDB events and audit logs will appear here."
                  />
                </div>
              ) : (
                <ul className="mt-4 divide-y divide-line">
                  {liveFeed.slice(0, 6).map((item) => (
                    <li
                      key={item.id}
                      className="flex items-center justify-between gap-4 py-3 text-sm"
                    >
                      <div className="flex items-center gap-2.5">
                        <span className="h-2 w-2 rounded-full bg-aqua" />
                        <span className="font-medium text-ink">{item.text}</span>
                      </div>
                      <span className="text-xs text-slate tabular-nums">
                        {formatTimestamp(item.at)}
                      </span>
                    </li>
                  ))}
                  {recentAudits.slice(0, 6).map((log) => (
                    <li
                      key={log.id}
                      className="flex items-center justify-between gap-4 py-3 text-sm"
                    >
                      <div className="flex items-center gap-2.5">
                        <span className="h-2 w-2 rounded-full bg-primary" />
                        <span className="text-ink">{log.summary}</span>
                      </div>
                      <span className="text-xs text-slate tabular-nums">
                        {formatTimestamp(log.createdAt)}
                      </span>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </>
        )}
      </div>
    </AdminLayout>
  );
}
