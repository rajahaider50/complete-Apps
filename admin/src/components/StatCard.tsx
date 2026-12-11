import type { ReactNode } from 'react';
import { useCountUp } from '../lib/helpers';

export function StatCard({
  label,
  value,
  icon,
  tone = 'primary',
  pulse = false,
  onClick,
}: {
  label: string;
  value: number;
  icon: ReactNode;
  tone?: 'primary' | 'amber' | 'success';
  pulse?: boolean;
  onClick?: () => void;
}) {
  const animated = useCountUp(value);

  const iconClasses =
    tone === 'amber'
      ? 'bg-warning-tint text-warning'
      : tone === 'success'
        ? 'bg-success-tint text-success'
        : 'bg-teal-tint text-primary';

  const cardClasses = `group flex w-full items-center justify-between rounded-card border bg-surface p-5 text-start shadow-hc-sm transition ${
    tone === 'amber' && value > 0
      ? 'border-warning/40'
      : 'border-line'
  } ${pulse && value > 0 ? 'hc-amber-pulse' : ''} ${
    onClick ? 'cursor-pointer hover:border-primary/40 hover:shadow-hc-md' : ''
  }`;

  const content = (
    <>
      <div>
        <p className="text-xs font-medium text-slate">{label}</p>
        <p className="mt-2 text-2xl font-bold tracking-tight text-ink tabular-nums">
          {animated}
        </p>
      </div>
      <div
        className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl ${iconClasses}`}
      >
        {icon}
      </div>
    </>
  );

  if (onClick) {
    return (
      <button type="button" onClick={onClick} className={cardClasses}>
        {content}
      </button>
    );
  }
  return <div className={cardClasses}>{content}</div>;
}
