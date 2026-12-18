import type { ReactNode } from 'react';

const STATUS_STYLES: Record<string, string> = {
  VERIFIED: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  CONFIRMED: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  COMPLETED: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  APPROVED: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  PAID: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  RESOLVED: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  ACTIVE: 'bg-emerald-50 text-emerald-700 ring-emerald-200',

  IN_PROGRESS: 'bg-blue-50 text-blue-700 ring-blue-200',
  ACCEPTED: 'bg-blue-50 text-blue-700 ring-blue-200',
  INSPECTION_COMPLETED: 'bg-blue-50 text-blue-700 ring-blue-200',
  IN_REVIEW: 'bg-blue-50 text-blue-700 ring-blue-200',

  REJECTED: 'bg-rose-50 text-rose-700 ring-rose-200',
  SUSPENDED: 'bg-rose-50 text-rose-700 ring-rose-200',
  CANCELLED: 'bg-rose-50 text-rose-700 ring-rose-200',
  DISPUTED: 'bg-rose-50 text-rose-700 ring-rose-200',
  QUOTATION_REJECTED: 'bg-rose-50 text-rose-700 ring-rose-200',
  ESTIMATE_REJECTED: 'bg-rose-50 text-rose-700 ring-rose-200',
  WORK_REJECTED: 'bg-rose-50 text-rose-700 ring-rose-200',
  TECHNICIAN_DECLINED: 'bg-rose-50 text-rose-700 ring-rose-200',
  REFUND_REQUIRED: 'bg-rose-50 text-rose-700 ring-rose-200',
  REFUNDED: 'bg-rose-50 text-rose-700 ring-rose-200',
  FAILED: 'bg-rose-50 text-rose-700 ring-rose-200',
  EXPIRED: 'bg-rose-50 text-rose-700 ring-rose-200',
  HIDDEN: 'bg-rose-50 text-rose-700 ring-rose-200',

  TECHNICIAN_ASSIGNED: 'bg-blue-50 text-blue-700 ring-blue-200',
  TECHNICIAN_ACCEPTED: 'bg-blue-50 text-blue-700 ring-blue-200',
  ESTIMATE_RECEIVED: 'bg-blue-50 text-blue-700 ring-blue-200',
  WORK_SUBMITTED: 'bg-blue-50 text-blue-700 ring-blue-200',
  PROCESSING: 'bg-blue-50 text-blue-700 ring-blue-200',
  INCLUDED_IN_PAYOUT: 'bg-blue-50 text-blue-700 ring-blue-200',
  AVAILABLE: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  DRAFT: 'bg-slate-100 text-slate-700 ring-slate-200',
  ON_HOLD: 'bg-slate-100 text-slate-700 ring-slate-200',
  DEMO: 'bg-amber-50 text-amber-800 ring-amber-200',
};

export function StatusBadge({ status }: { status: string }) {
  const key = status.toUpperCase();
  const style = STATUS_STYLES[key] ?? 'bg-amber-50 text-amber-700 ring-amber-200';
  return (
    <span
      className={`inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-semibold ring-1 ring-inset ${style}`}
    >
      {key.replaceAll('_', ' ')}
    </span>
  );
}

export function PageHeader({
  title,
  subtitle,
  action,
}: {
  title: string;
  subtitle: string;
  action?: ReactNode;
}) {
  return (
    <div className="mb-6 flex flex-wrap items-center justify-between gap-4">
      <div>
        <h1 className="font-display text-2xl font-bold tracking-tight text-hearth">{title}</h1>
        <p className="mt-1 text-sm text-slate-600">{subtitle}</p>
      </div>
      {action}
    </div>
  );
}

export function StatCard({
  label,
  value,
  hint,
  accent = false,
}: {
  label: string;
  value: string | number;
  hint?: string;
  accent?: boolean | 'amber' | 'red' | 'teal';
}) {
  const valueColor =
    accent === 'amber'
      ? 'text-accent'
      : accent === 'red'
        ? 'text-rose-600'
        : accent === true || accent === 'teal'
          ? 'text-primary'
          : 'text-hearth';

  return (
    <div className="rounded-2xl border border-hairline bg-white p-5">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">{label}</p>
      <p className={`font-display tabular-nums mt-2 text-2xl font-bold ${valueColor}`}>
        {value}
      </p>
      {hint && <p className="mt-1 text-xs text-slate-500">{hint}</p>}
    </div>
  );
}

export function DataState({
  isLoading,
  isError,
  error,
  isEmpty,
  emptyMessage = 'No records found.',
  children,
}: {
  isLoading: boolean;
  isError?: boolean;
  error?: unknown;
  isEmpty?: boolean;
  emptyMessage?: string;
  children: ReactNode;
}) {
  if (isLoading) {
    return (
      <div className="rounded-2xl border border-hairline bg-white p-12 text-center text-sm text-slate-500">
        Loading records...
      </div>
    );
  }
  if (isError) {
    const msg = error instanceof Error ? error.message : 'Failed to load records.';
    return (
      <div className="rounded-2xl border border-rose-200 bg-rose-50 p-6 text-sm text-rose-700">
        {msg}
      </div>
    );
  }
  if (isEmpty) {
    return (
      <div className="rounded-2xl border border-hairline bg-white p-12 text-center text-sm text-slate-500">
        {emptyMessage}
      </div>
    );
  }
  return <>{children}</>;
}

export function ConfirmModal({
  open,
  title,
  message,
  confirmLabel = 'Confirm',
  cancelLabel = 'Cancel',
  danger = false,
  busy = false,
  onConfirm,
  onCancel,
}: {
  open: boolean;
  title: string;
  message: string;
  confirmLabel?: string;
  cancelLabel?: string;
  danger?: boolean;
  busy?: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}) {
  if (!open) return null;
  return (
    <div
      role="dialog"
      aria-modal="true"
      className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4"
    >
      <div className="w-full max-w-md rounded-2xl border border-hairline bg-white p-6 shadow-xl space-y-4">
        <h2 className="font-display text-lg font-bold text-hearth">{title}</h2>
        <p className="text-sm text-slate-600 leading-relaxed">{message}</p>
        <div className="flex justify-end gap-2.5 pt-2">
          <button
            type="button"
            disabled={busy}
            onClick={onCancel}
            className="rounded-xl border border-hairline px-4 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
          >
            {cancelLabel}
          </button>
          <button
            type="button"
            disabled={busy}
            onClick={onConfirm}
            className={`rounded-xl px-4 py-2 text-xs font-semibold text-white cursor-pointer disabled:opacity-60 ${
              danger ? 'bg-rose-600 hover:bg-rose-700' : 'bg-primary hover:bg-primary-dark'
            }`}
          >
            {busy ? 'Processing...' : confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}

export function Modal({
  open,
  title,
  onClose,
  children,
}: {
  open: boolean;
  title: string;
  onClose: () => void;
  children: ReactNode;
}) {
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
      <div className="max-h-[90vh] w-full max-w-xl overflow-y-auto rounded-2xl border border-hairline bg-white p-6 shadow-xl">
        <div className="mb-4 flex items-center justify-between border-b border-hairline pb-3">
          <h2 className="font-display text-lg font-bold text-hearth">{title}</h2>
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg px-2.5 py-1 text-sm font-medium text-slate-500 hover:bg-surface-soft hover:text-hearth cursor-pointer"
          >
            Close
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}
