import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Banknote, Gavel, History } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatusBadge } from '../components/ui';
import type { Booking } from '../types/admin';

const BOOKING_STATUSES = [
  '',
  'REQUESTED',
  'TECHNICIAN_ASSIGNED',
  'TECHNICIAN_ACCEPTED',
  'TECHNICIAN_DECLINED',
  'ESTIMATE_RECEIVED',
  'AWAITING_CUSTOMER_APPROVAL',
  'QUOTATION_SENT',
  'QUOTATION_REJECTED',
  'INSPECTION_SCHEDULED',
  'INSPECTION_COMPLETED',
  'CONFIRMED',
  'IN_PROGRESS',
  'WORK_SUBMITTED',
  'WORK_REJECTED',
  'AWAITING_PAYMENT',
  'COMPLETED',
  'ON_HOLD',
  'REFUND_REQUIRED',
  'DISPUTED',
  'CANCELLED',
];

export function BookingsPage() {
  const queryClient = useQueryClient();
  const [statusFilter, setStatusFilter] = useState('');
  const [typeFilter, setTypeFilter] = useState('');

  const [historyBooking, setHistoryBooking] = useState<Booking | null>(null);
  const [disputeBooking, setDisputeBooking] = useState<Booking | null>(null);
  const [disputeResolution, setDisputeResolution] = useState<'COMPLETED' | 'CANCELLED'>('COMPLETED');
  const [disputeReason, setDisputeReason] = useState('');
  const [disputeError, setDisputeError] = useState<string | null>(null);

  const [cashBooking, setCashBooking] = useState<Booking | null>(null);
  const [cashNotes, setCashNotes] = useState('');
  const [cashError, setCashError] = useState<string | null>(null);
  const [cashSuccess, setCashSuccess] = useState<string | null>(null);

  const bookingsQuery = useQuery({
    queryKey: ['admin-bookings', statusFilter, typeFilter],
    queryFn: () =>
      adminApi.getBookings({
        status: statusFilter || undefined,
        booking_type: typeFilter || undefined,
      }),
  });

  const historyQuery = useQuery({
    queryKey: ['admin-booking-history', historyBooking?.id],
    queryFn: () => adminApi.getBookingHistory(historyBooking!.id),
    enabled: Boolean(historyBooking),
  });

  const disputeMutation = useMutation({
    mutationFn: ({
      id,
      status,
      reason,
    }: {
      id: string;
      status: 'COMPLETED' | 'CANCELLED';
      reason: string;
    }) => adminApi.resolveDispute(id, status, reason),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-bookings'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-audit-logs'] }),
      ]);
      setDisputeBooking(null);
      setDisputeReason('');
      setDisputeError(null);
    },
    onError: (err) => setDisputeError(extractErrorMessage(err)),
  });

  const cashMutation = useMutation({
    mutationFn: ({ bookingId, notes }: { bookingId: string; notes: string }) =>
      adminApi.confirmCashPayment(bookingId, notes, `admin-cash-${bookingId}`),
    onSuccess: async (payment) => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-payments'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-bookings'] }),
      ]);
      setCashSuccess(
        `Confirmed NPR ${payment.amount} (${payment.transaction_reference || payment.status}).`,
      );
      setCashError(null);
    },
    onError: (err) => {
      setCashSuccess(null);
      setCashError(extractErrorMessage(err));
    },
  });

  const bookings = bookingsQuery.data ?? [];

  return (
    <div>
      <PageHeader
        title="Bookings & Dispute Resolution"
        subtitle="Inspect platform bookings, trace status audit timelines, resolve customer/technician disputes, and confirm cash settlements."
      />

      <div className="flex flex-wrap gap-3 mb-5">
        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
        >
          {BOOKING_STATUSES.map((s) => (
            <option key={s || 'ALL'} value={s}>
              {s ? s.replaceAll('_', ' ') : 'All Statuses'}
            </option>
          ))}
        </select>

        <select
          value={typeFilter}
          onChange={(e) => setTypeFilter(e.target.value)}
          className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
        >
          <option value="">All Booking Types</option>
          <option value="QUOTE_REQUIRED">QUOTE REQUIRED</option>
          <option value="INSPECTION_FIRST">INSPECTION FIRST</option>
        </select>
      </div>

      <DataState
        isLoading={bookingsQuery.isLoading}
        isError={bookingsQuery.isError}
        error={bookingsQuery.error ? extractErrorMessage(bookingsQuery.error) : undefined}
        isEmpty={bookings.length === 0}
        emptyMessage="No bookings match the selected filters."
      >
        <div className="space-y-3">
          {bookings.map((b) => (
            <div
              key={b.id}
              className="rounded-2xl border border-hairline bg-white p-5"
            >
              <div className="flex flex-col lg:flex-row lg:items-start justify-between gap-4">
                <div className="space-y-1.5 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="font-display text-base font-bold text-hearth">{b.service_name}</h3>
                    <StatusBadge status={b.status} />
                    <span className="rounded-md bg-surface-soft px-2 py-0.5 text-[11px] font-semibold text-hearth">
                      {b.booking_type.replaceAll('_', ' ')}
                    </span>
                  </div>

                  <p className="text-sm text-slate-600">
                    Customer: <strong className="text-slate-800">{b.customer_name}</strong> (
                    {b.customer_phone}) &bull; Technician:{' '}
                    <strong className="text-slate-800">{b.technician_name}</strong>
                  </p>

                  <p className="text-xs text-slate-500">
                    Address: {b.address.street_address}, {b.address.city}, {b.address.district}
                    {b.address.ward_number ? ` (Ward ${b.address.ward_number})` : ''} &bull;
                    Preferred:{' '}
                    {b.preferred_datetime
                      ? new Date(b.preferred_datetime).toLocaleString()
                      : 'Not specified'}
                  </p>

                  {b.description && <p className="text-sm text-slate-700 pt-1">{b.description}</p>}

                  <div className="flex flex-wrap gap-4 text-xs pt-1 text-slate-700">
                    {b.final_price && (
                      <span>
                        <strong>Final Price:</strong> NPR {b.final_price}
                      </span>
                    )}
                    {b.direct_agreed_price && (
                      <span>
                        <strong>Agreed Price:</strong> NPR {b.direct_agreed_price}
                      </span>
                    )}
                  </div>

                  {b.dispute_reason && (
                    <div className="mt-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-800">
                      <strong>Dispute Reason:</strong> {b.dispute_reason}
                    </div>
                  )}
                  {b.resolution_note && (
                    <div className="mt-2 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs text-emerald-800">
                      <strong>Resolution Note:</strong> {b.resolution_note}
                    </div>
                  )}
                  {b.cancellation_reason && (
                    <div className="mt-2 rounded-lg border border-hairline bg-surface-soft px-3 py-2 text-xs text-slate-700">
                      <strong>Cancellation Reason:</strong> {b.cancellation_reason}
                    </div>
                  )}
                </div>

                <div className="flex flex-wrap lg:flex-col gap-2 shrink-0">
                  <button
                    type="button"
                    onClick={() => setHistoryBooking(b)}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer"
                  >
                    <History className="h-3.5 w-3.5" />
                    Activity Timeline
                  </button>

                  {b.status === 'DISPUTED' && (
                    <button
                      type="button"
                      onClick={() => {
                        setDisputeError(null);
                        setDisputeResolution('COMPLETED');
                        setDisputeReason('');
                        setDisputeBooking(b);
                      }}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-red-600 hover:bg-red-700 px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                    >
                      <Gavel className="h-3.5 w-3.5" />
                      Resolve Dispute
                    </button>
                  )}

                  {b.status === 'COMPLETED' && (
                    <button
                      type="button"
                      onClick={() => {
                        setCashError(null);
                        setCashSuccess(null);
                        setCashNotes('Cash payment verified by admin');
                        setCashBooking(b);
                      }}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-primary hover:bg-primary-dark px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                    >
                      <Banknote className="h-3.5 w-3.5" />
                      Confirm Cash Payment
                    </button>
                  )}
                </div>
              </div>
            </div>
          ))}
        </div>
      </DataState>

      <Modal
        open={Boolean(historyBooking)}
        title={`Booking Activity — ${historyBooking?.service_name ?? ''}`}
        onClose={() => setHistoryBooking(null)}
      >
        <DataState
          isLoading={historyQuery.isLoading}
          isError={historyQuery.isError}
          error={historyQuery.error ? extractErrorMessage(historyQuery.error) : undefined}
          isEmpty={!historyQuery.data?.length}
          emptyMessage="No activity events recorded."
        >
          <ol className="space-y-3 border-l-2 border-slate-200 pl-4">
            {(historyQuery.data ?? []).map((log) => (
              <li key={log.id} className="text-sm">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-semibold text-slate-900">{log.action}</span>
                  {log.from_status && log.to_status && (
                    <span className="text-xs text-slate-500">
                      {log.from_status} &rarr; {log.to_status}
                    </span>
                  )}
                </div>
                <p className="text-xs text-slate-500">
                  {log.actor_name || 'System'} &bull; {new Date(log.created_at).toLocaleString()}
                </p>
                {log.note && <p className="text-xs text-slate-700 mt-1">{log.note}</p>}
              </li>
            ))}
          </ol>
        </DataState>
      </Modal>

      <Modal
        open={Boolean(disputeBooking)}
        title={`Resolve Dispute — ${disputeBooking?.service_name ?? ''}`}
        onClose={() => setDisputeBooking(null)}
      >
        <div className="space-y-4">
          {disputeError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {disputeError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Target Outcome
            </label>
            <select
              value={disputeResolution}
              onChange={(e) =>
                setDisputeResolution(e.target.value as 'COMPLETED' | 'CANCELLED')
              }
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            >
              <option value="COMPLETED">Mark COMPLETED (release to settlement)</option>
              <option value="CANCELLED">Mark CANCELLED (void job)</option>
            </select>
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Resolution Reason (required)
            </label>
            <textarea
              rows={3}
              value={disputeReason}
              onChange={(e) => setDisputeReason(e.target.value)}
              placeholder="Document investigation findings and decision..."
              className="w-full rounded-lg border border-slate-300 p-2.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>

          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setDisputeBooking(null)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={disputeMutation.isPending}
              onClick={() => {
                if (!disputeBooking) return;
                if (!disputeReason.trim()) {
                  setDisputeError('Resolution reason is required.');
                  return;
                }
                disputeMutation.mutate({
                  id: disputeBooking.id,
                  status: disputeResolution,
                  reason: disputeReason.trim(),
                });
              }}
              className="rounded-lg bg-red-600 hover:bg-red-700 disabled:opacity-60 px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {disputeMutation.isPending ? 'Resolving...' : 'Apply Resolution'}
            </button>
          </div>
        </div>
      </Modal>

      <Modal
        open={Boolean(cashBooking)}
        title={`Confirm Cash Payment — ${cashBooking?.service_name ?? ''}`}
        onClose={() => setCashBooking(null)}
      >
        <div className="space-y-4">
          {cashError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {cashError}
            </div>
          )}
          {cashSuccess && (
            <div className="rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs text-emerald-800">
              {cashSuccess}
            </div>
          )}
          <div className="rounded-lg bg-slate-50 border border-slate-200 p-3 text-xs text-slate-700 space-y-1">
            <p>
              <strong>Booking ID:</strong> {cashBooking?.id}
            </p>
            <p>
              <strong>Amount Due:</strong> NPR{' '}
              {cashBooking?.final_price || cashBooking?.direct_agreed_price || 'N/A'}
            </p>
            <p>
              <strong>Idempotency Key:</strong>{' '}
              <code className="font-mono">admin-cash-{cashBooking?.id}</code>
            </p>
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Settlement Notes
            </label>
            <textarea
              rows={2}
              value={cashNotes}
              onChange={(e) => setCashNotes(e.target.value)}
              className="w-full rounded-lg border border-slate-300 p-2.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setCashBooking(null)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer"
            >
              Close
            </button>
            {!cashSuccess && (
              <button
                type="button"
                disabled={cashMutation.isPending}
                onClick={() => {
                  if (!cashBooking) return;
                  cashMutation.mutate({
                    bookingId: cashBooking.id,
                    notes: cashNotes.trim(),
                  });
                }}
                className="rounded-lg bg-primary hover:bg-primary-dark disabled:opacity-60 px-4 py-2 text-xs font-semibold text-white cursor-pointer"
              >
                {cashMutation.isPending ? 'Confirming...' : 'Confirm Cash Settlement'}
              </button>
            )}
          </div>
        </div>
      </Modal>
    </div>
  );
}
