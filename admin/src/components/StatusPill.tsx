import {
  AlertTriangle,
  Ban,
  CheckCircle2,
  Clock,
  ShieldCheck,
  Trash2,
  XCircle,
} from 'lucide-react';
import type { ReactNode } from 'react';
import { useI18n } from '../context/I18nContext';

type AnyStatus =
  | 'PENDING'
  | 'APPROVED'
  | 'CONFIRMED'
  | 'COMPLETED'
  | 'REJECTED'
  | 'DECLINED'
  | 'CANCELLED'
  | 'SUSPENDED'
  | 'ACTIVE'
  | 'DELETED'
  | string;

export function StatusPill({ status }: { status: AnyStatus }) {
  const { t } = useI18n();
  const norm = status.toUpperCase();

  let classes = 'bg-slate/10 text-slate border-line';
  let icon: ReactNode = <Clock className="h-3.5 w-3.5" strokeWidth={1.75} />;
  let label = norm;

  if (norm === 'PENDING') {
    classes = 'bg-warning-tint text-warning border-warning/25';
    icon = <Clock className="h-3.5 w-3.5" strokeWidth={1.75} />;
    label = t('statusPending');
  } else if (norm === 'APPROVED' || norm === 'CONFIRMED' || norm === 'ACTIVE') {
    classes = 'bg-success-tint text-success border-success/25';
    icon =
      norm === 'APPROVED' ? (
        <ShieldCheck className="h-3.5 w-3.5" strokeWidth={1.75} />
      ) : (
        <CheckCircle2 className="h-3.5 w-3.5" strokeWidth={1.75} />
      );
    label =
      norm === 'APPROVED'
        ? t('statusApproved')
        : norm === 'ACTIVE'
          ? t('statusActive')
          : t('statusConfirmed');
  } else if (norm === 'COMPLETED') {
    classes = 'bg-teal-tint text-primary border-primary/20';
    icon = <CheckCircle2 className="h-3.5 w-3.5" strokeWidth={1.75} />;
    label = t('statusCompleted');
  } else if (norm === 'REJECTED' || norm === 'DECLINED' || norm === 'CANCELLED') {
    classes = 'bg-error-tint text-error border-error/25';
    icon = <XCircle className="h-3.5 w-3.5" strokeWidth={1.75} />;
    label =
      norm === 'REJECTED'
        ? t('statusRejected')
        : norm === 'DECLINED'
          ? t('statusDeclined')
          : t('statusCancelled');
  } else if (norm === 'SUSPENDED') {
    classes = 'bg-slate/15 text-slate border-slate/25';
    icon = <Ban className="h-3.5 w-3.5" strokeWidth={1.75} />;
    label = t('statusSuspended');
  } else if (norm === 'DELETED') {
    classes = 'bg-slate/10 text-slate border-line';
    icon = <Trash2 className="h-3.5 w-3.5" strokeWidth={1.75} />;
    label = t('statusDeleted');
  } else {
    icon = <AlertTriangle className="h-3.5 w-3.5" strokeWidth={1.75} />;
  }

  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs font-semibold whitespace-nowrap ${classes}`}
    >
      {icon}
      <span>{label}</span>
    </span>
  );
}
