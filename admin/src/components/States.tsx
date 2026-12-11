import { AlertCircle, Inbox, RefreshCw, X } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { useI18n } from '../context/I18nContext';

export function LoadingSkeleton({ rows = 5 }: { rows?: number }) {
  return (
    <div className="space-y-3" aria-busy="true" aria-label="Loading">
      {Array.from({ length: rows }).map((_, i) => (
        <div
          key={i}
          className="h-14 w-full animate-pulse rounded-card border border-line bg-surface/80"
        />
      ))}
    </div>
  );
}

export function EmptyState({
  title,
  description,
  action,
  icon,
}: {
  title: string;
  description?: string;
  action?: ReactNode;
  icon?: ReactNode;
}) {
  return (
    <div className="flex flex-col items-center justify-center rounded-card border border-dashed border-line bg-surface px-6 py-12 text-center shadow-hc-sm">
      <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-full bg-teal-tint text-primary">
        {icon ?? <Inbox className="h-6 w-6" strokeWidth={1.75} />}
      </div>
      <h3 className="text-base font-semibold text-ink">{title}</h3>
      {description ? (
        <p className="mt-1 max-w-md text-sm text-slate">{description}</p>
      ) : null}
      {action ? <div className="mt-4">{action}</div> : null}
    </div>
  );
}

export function ErrorBanner({
  message,
  onRetry,
}: {
  message: string;
  onRetry?: () => void;
}) {
  const { t } = useI18n();
  return (
    <div
      role="alert"
      className="flex flex-wrap items-center justify-between gap-3 rounded-card border border-error/25 bg-error-tint px-4 py-3 text-sm text-error"
    >
      <div className="flex items-center gap-2.5">
        <AlertCircle className="h-4 w-4 shrink-0" strokeWidth={1.75} />
        <span>{message}</span>
      </div>
      {onRetry ? (
        <button
          type="button"
          onClick={onRetry}
          className="inline-flex min-h-[36px] items-center gap-1.5 rounded-pill border border-error/40 bg-surface px-3 py-1.5 text-xs font-semibold text-error hover:bg-error-tint"
        >
          <RefreshCw className="h-3.5 w-3.5" strokeWidth={1.75} />
          <span>{t('retry')}</span>
        </button>
      ) : null}
    </div>
  );
}

export function ConfirmModal({
  open,
  title,
  description,
  confirmLabel,
  destructive = false,
  reasonOptions,
  requireReason = false,
  requireTypedText,
  busy = false,
  onClose,
  onConfirm,
}: {
  open: boolean;
  title: string;
  description: string;
  confirmLabel: string;
  destructive?: boolean;
  reasonOptions?: ReadonlyArray<string>;
  requireReason?: boolean;
  requireTypedText?: string;
  busy?: boolean;
  onClose: () => void;
  onConfirm: (reason: string) => void;
}) {
  const { t } = useI18n();
  const [selectedOption, setSelectedOption] = useState<string>(
    reasonOptions?.[0] ?? '',
  );
  const [reasonText, setReasonText] = useState('');
  const [typedText, setTypedText] = useState('');

  if (!open) return null;

  const combinedReason = reasonOptions
    ? selectedOption === 'Other'
      ? reasonText.trim()
      : reasonText.trim()
        ? `${selectedOption}: ${reasonText.trim()}`
        : selectedOption
    : reasonText.trim();

  const reasonOk = !requireReason || combinedReason.length > 0;
  const typedOk = !requireTypedText || typedText.trim() === requireTypedText;
  const canConfirm = reasonOk && typedOk && !busy;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-ink/40 p-4 backdrop-blur-sm"
      role="dialog"
      aria-modal="true"
    >
      <div className="w-full max-w-md rounded-dialog border border-line bg-surface p-6 shadow-hc-md">
        <div className="flex items-start justify-between gap-4">
          <h3 className="text-lg font-semibold text-ink">{title}</h3>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close modal"
            className="flex h-9 w-9 items-center justify-center rounded-full text-slate hover:bg-bg"
          >
            <X className="h-4 w-4" strokeWidth={1.75} />
          </button>
        </div>

        <p className="mt-2 text-sm text-slate">{description}</p>

        {reasonOptions ? (
          <div className="mt-4">
            <label className="mb-1.5 block text-xs font-semibold text-ink">
              Reason category
            </label>
            <select
              value={selectedOption}
              onChange={(e) => setSelectedOption(e.target.value)}
              className="h-11 w-full rounded-input border border-line bg-surface px-3 text-sm text-ink focus:border-primary focus:outline-none"
            >
              {reasonOptions.map((opt) => (
                <option key={opt} value={opt}>
                  {opt}
                </option>
              ))}
            </select>
          </div>
        ) : null}

        {requireReason ? (
          <div className="mt-3">
            <label className="mb-1.5 block text-xs font-semibold text-ink">
              {reasonOptions ? 'Additional details' : 'Reason (required)'}
            </label>
            <textarea
              rows={3}
              value={reasonText}
              onChange={(e) => setReasonText(e.target.value)}
              placeholder="Enter clear reason..."
              className="w-full rounded-input border border-line bg-surface p-3 text-sm text-ink focus:border-primary focus:outline-none"
            />
          </div>
        ) : null}

        {requireTypedText ? (
          <div className="mt-4">
            <label className="mb-1.5 block text-xs font-semibold text-error">
              Type <span className="font-mono font-bold">{requireTypedText}</span> to confirm
            </label>
            <input
              type="text"
              value={typedText}
              onChange={(e) => setTypedText(e.target.value)}
              placeholder={requireTypedText}
              className="h-11 w-full rounded-input border border-line bg-surface px-3 text-sm text-ink focus:border-error focus:outline-none"
            />
          </div>
        ) : null}

        <div className="mt-6 flex items-center justify-end gap-3">
          <button
            type="button"
            onClick={onClose}
            disabled={busy}
            className="min-h-[44px] rounded-pill border border-line bg-surface px-5 text-sm font-semibold text-slate hover:bg-bg"
          >
            {t('cancel')}
          </button>
          <button
            type="button"
            disabled={!canConfirm}
            onClick={() => onConfirm(combinedReason)}
            className={`min-h-[44px] rounded-pill px-5 text-sm font-semibold transition disabled:opacity-40 ${
              destructive
                ? 'border border-error bg-error text-white hover:bg-error/90'
                : 'bg-primary text-white hover:bg-primary-pressed'
            }`}
          >
            {busy ? 'Processing...' : confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}
