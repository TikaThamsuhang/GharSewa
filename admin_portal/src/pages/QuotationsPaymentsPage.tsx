import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { CheckCircle2, Play, PlusCircle, RotateCcw, XCircle } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatCard, StatusBadge } from '../components/ui';
import type { TechnicianPayoutBatch } from '../types/admin';

export function QuotationsPaymentsPage() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<'quotations' | 'payments' | 'payouts'>('payouts');
  const [quoteStatus, setQuoteStatus] = useState('');
  const [payoutStatus, setPayoutStatus] = useState('');
  const [feedback, setFeedback] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);

  const [markPaidTarget, setMarkPaidTarget] = useState<TechnicianPayoutBatch | null>(null);
  const [txRef, setTxRef] = useState('');
  const [txNotes, setTxNotes] = useState('');

  const [markFailedTarget, setMarkFailedTarget] = useState<TechnicianPayoutBatch | null>(null);
  const [failReason, setFailReason] = useState('');

  const [refundBookingId, setRefundBookingId] = useState<string | null>(null);
  const [refundReason, setRefundReason] = useState('');

  const quotesQuery = useQuery({
    queryKey: ['admin-quotations', quoteStatus],
    queryFn: () => adminApi.getQuotations({ status: quoteStatus || undefined }),
  });

  const paymentsQuery = useQuery({
    queryKey: ['admin-payments'],
    queryFn: adminApi.getPayments,
  });

  const finSummaryQuery = useQuery({
    queryKey: ['admin-financial-summary'],
    queryFn: adminApi.getFinancialSummary,
  });

  const payoutsQuery = useQuery({
    queryKey: ['admin-payouts', payoutStatus],
    queryFn: () => adminApi.getAdminPayouts(payoutStatus || undefined),
  });

  const refreshFinance = async () => {
    await Promise.all([
      queryClient.invalidateQueries({ queryKey: ['admin-payouts'] }),
      queryClient.invalidateQueries({ queryKey: ['admin-financial-summary'] }),
      queryClient.invalidateQueries({ queryKey: ['admin-payments'] }),
      queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
    ]);
  };

  const generateMutation = useMutation({
    mutationFn: (includeCurrentWeek: boolean) => adminApi.generateWeeklyPayouts(includeCurrentWeek),
    onSuccess: async (created) => {
      await refreshFinance();
      setFeedback({
        kind: 'ok',
        text: `Generated ${created.length} Monday weekly payout batch(es).`,
      });
    },
    onError: (err) => setFeedback({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const processMutation = useMutation({
    mutationFn: (id: string) => adminApi.processPayout(id),
    onSuccess: async () => {
      await refreshFinance();
      setFeedback({ kind: 'ok', text: 'Payout moved to PROCESSING.' });
    },
    onError: (err) => setFeedback({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const markPaidMutation = useMutation({
    mutationFn: () =>
      adminApi.markPayoutPaid(markPaidTarget!.id, txRef.trim(), txNotes.trim()),
    onSuccess: async () => {
      await refreshFinance();
      setMarkPaidTarget(null);
      setTxRef('');
      setTxNotes('');
      setFeedback({ kind: 'ok', text: 'Payout marked PAID with transaction reference.' });
    },
    onError: (err) => setFeedback({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const markFailedMutation = useMutation({
    mutationFn: () =>
      adminApi.markPayoutFailed(markFailedTarget!.id, failReason.trim()),
    onSuccess: async () => {
      await refreshFinance();
      setMarkFailedTarget(null);
      setFailReason('');
      setFeedback({ kind: 'ok', text: 'Payout marked FAILED; payable balance retained for retry.' });
    },
    onError: (err) => setFeedback({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const refundMutation = useMutation({
    mutationFn: () => adminApi.refundPayment(refundBookingId!, refundReason.trim()),
    onSuccess: async () => {
      await refreshFinance();
      setRefundBookingId(null);
      setRefundReason('');
      setFeedback({ kind: 'ok', text: 'Refund processed and technician earning reversed.' });
    },
    onError: (err) => setFeedback({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const quotes = quotesQuery.data ?? [];
  const payments = paymentsQuery.data ?? [];
  const payouts = payoutsQuery.data ?? [];
  const fin = finSummaryQuery.data;

  return (
    <div>
      <PageHeader
        title="Financials, Price Estimates & Weekly Payouts"
        subtitle="Track verified customer demo payments, 5% GHARSEWA commission, Mon–Sun technician earnings, and Monday payout batches."
        action={
          <div className="flex flex-wrap gap-2">
            <button
              type="button"
              disabled={generateMutation.isPending}
              onClick={() => generateMutation.mutate(false)}
              className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
            >
              <PlusCircle className="h-4 w-4 text-primary" />
              Generate Closed Week Payouts
            </button>
            <button
              type="button"
              disabled={generateMutation.isPending}
              onClick={() => generateMutation.mutate(true)}
              className="inline-flex items-center gap-1.5 rounded-xl bg-primary hover:bg-primary-dark px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              <PlusCircle className="h-4 w-4" />
              Generate (Include Current Week)
            </button>
          </div>
        }
      />

      {fin && (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
          <StatCard
            label="Customer Payments"
            value={`NPR ${Number(fin.total_customer_payments_npr || 0).toLocaleString()}`}
            hint={`Refunds: NPR ${fin.total_refunds_npr}`}
          />
          <StatCard
            label="GHARSEWA 5% Commission"
            value={`NPR ${Number(fin.total_gharsewa_commission_npr || 0).toLocaleString()}`}
            hint="95% allocated to technicians"
            accent="teal"
          />
          <StatCard
            label="Available Tech Balances"
            value={`NPR ${Number(fin.available_technician_balances_npr || 0).toLocaleString()}`}
            hint={`Held/Pending: NPR ${fin.pending_or_held_earnings_npr}`}
            accent="amber"
          />
          <StatCard
            label="Weekly Payouts"
            value={`${fin.payouts.pending_count + fin.payouts.processing_count} Open`}
            hint={`Paid: NPR ${fin.payouts.paid_npr} (${fin.payouts.paid_count}) • Failed: ${fin.payouts.failed_count}`}
          />
        </div>
      )}

      {feedback && (
        <div
          className={`mb-4 rounded-xl border px-4 py-2.5 text-sm ${
            feedback.kind === 'ok'
              ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
              : 'border-rose-200 bg-rose-50 text-rose-700'
          }`}
        >
          {feedback.text}
        </div>
      )}

      <div className="flex flex-wrap gap-2 mb-5">
        <button
          type="button"
          onClick={() => setTab('payouts')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'payouts'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Weekly Payouts ({payouts.length})
        </button>
        <button
          type="button"
          onClick={() => setTab('payments')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'payments'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Customer Payments ({payments.length})
        </button>
        <button
          type="button"
          onClick={() => setTab('quotations')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'quotations'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Price Estimates ({quotes.length})
        </button>
      </div>

      {tab === 'payouts' && (
        <>
          <div className="mb-4">
            <select
              value={payoutStatus}
              onChange={(e) => setPayoutStatus(e.target.value)}
              className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm"
            >
              <option value="">All Payout Statuses</option>
              <option value="PENDING">PENDING</option>
              <option value="PROCESSING">PROCESSING</option>
              <option value="PAID">PAID</option>
              <option value="FAILED">FAILED</option>
            </select>
          </div>
          <DataState
            isLoading={payoutsQuery.isLoading}
            isError={payoutsQuery.isError}
            error={payoutsQuery.error ? extractErrorMessage(payoutsQuery.error) : undefined}
            isEmpty={payouts.length === 0}
            emptyMessage="No weekly payout batches yet. Generate Monday payouts above."
          >
            <div className="space-y-3">
              {payouts.map((p) => (
                <div
                  key={p.id}
                  className="rounded-2xl border border-hairline bg-white p-5 flex flex-col lg:flex-row lg:items-center justify-between gap-4"
                >
                  <div className="space-y-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <h3 className="font-display text-sm font-bold text-hearth">
                        {p.technician_name} ({p.technician_phone})
                      </h3>
                      <StatusBadge status={p.status} />
                      <span className="text-xs font-mono text-slate-500">
                        {p.period_start} &rarr; {p.period_end}
                      </span>
                    </div>
                    <p className="text-xs text-slate-700">
                      Gross: NPR {p.gross_earnings} &minus; 5% Fee: NPR {p.commission_total} ={' '}
                      <strong className="text-primary">Net Payable: NPR {p.net_payable_amount}</strong>
                    </p>
                    <p className="text-xs text-slate-500">
                      Method: {p.method_snapshot?.method_type || 'UNSET'}{' '}
                      {p.method_snapshot?.bank_name ? `• ${p.method_snapshot.bank_name}` : ''}{' '}
                      {p.method_snapshot?.account_number || p.method_snapshot?.wallet_number || ''}
                      {p.transaction_reference && ` • Txn Ref: ${p.transaction_reference}`}
                    </p>
                    {p.failure_reason && (
                      <p className="text-xs text-rose-700">Failure: {p.failure_reason}</p>
                    )}
                  </div>

                  <div className="flex flex-wrap gap-2 shrink-0">
                    {(p.status === 'PENDING' || p.status === 'FAILED') && (
                      <button
                        type="button"
                        onClick={() => processMutation.mutate(p.id)}
                        className="inline-flex items-center gap-1 rounded-xl bg-hearth px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                      >
                        <Play className="h-3.5 w-3.5" /> Start Processing
                      </button>
                    )}
                    {p.status === 'PROCESSING' && (
                      <>
                        <button
                          type="button"
                          onClick={() => {
                            setTxRef('');
                            setTxNotes('');
                            setMarkPaidTarget(p);
                          }}
                          className="inline-flex items-center gap-1 rounded-xl bg-primary px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" /> Authorize & Mark Paid
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setFailReason('');
                            setMarkFailedTarget(p);
                          }}
                          className="inline-flex items-center gap-1 rounded-xl border border-rose-200 bg-rose-50 px-3.5 py-2 text-xs font-semibold text-rose-700 cursor-pointer"
                        >
                          <XCircle className="h-3.5 w-3.5" /> Mark Failed
                        </button>
                      </>
                    )}
                  </div>
                </div>
              ))}
            </div>
          </DataState>
        </>
      )}

      {tab === 'quotations' && (
        <>
          <div className="mb-4">
            <select
              value={quoteStatus}
              onChange={(e) => setQuoteStatus(e.target.value)}
              className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
            >
              <option value="">All Price Estimate Statuses</option>
              <option value="DRAFT">DRAFT</option>
              <option value="PENDING">PENDING</option>
              <option value="ACCEPTED">ACCEPTED</option>
              <option value="REJECTED">REJECTED</option>
              <option value="EXPIRED">EXPIRED</option>
            </select>
          </div>

          <DataState
            isLoading={quotesQuery.isLoading}
            isError={quotesQuery.isError}
            error={quotesQuery.error ? extractErrorMessage(quotesQuery.error) : undefined}
            isEmpty={quotes.length === 0}
            emptyMessage="No price estimates recorded."
          >
            <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
              <table className="min-w-full divide-y divide-slate-200 text-sm">
                <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                  <tr>
                    <th className="px-4 py-3">Service</th>
                    <th className="px-4 py-3">Parties</th>
                    <th className="px-4 py-3">Version</th>
                    <th className="px-4 py-3">Breakdown (NPR)</th>
                    <th className="px-4 py-3">Status</th>
                    <th className="px-4 py-3">Valid Until</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {quotes.map((q) => (
                    <tr key={q.id} className="hover:bg-slate-50/60">
                      <td className="px-4 py-3">
                        <p className="font-semibold text-slate-900">{q.service_name}</p>
                        <p className="text-xs text-slate-500">Booking: {q.booking_status}</p>
                      </td>
                      <td className="px-4 py-3 text-xs text-slate-700">
                        <p>Cust: {q.customer_name}</p>
                        <p>Tech: {q.technician_name || 'Unassigned'}</p>
                      </td>
                      <td className="px-4 py-3 font-mono text-xs">
                        v{q.version} {q.approval_channel ? `(${q.approval_channel})` : ''}
                      </td>
                      <td className="px-4 py-3 text-xs">
                        <p className="font-bold text-slate-900">Total: NPR {q.total_amount}</p>
                        <p className="text-slate-500">
                          L:{q.labour_cost} + M:{q.material_cost} + A:{q.additional_cost}
                        </p>
                      </td>
                      <td className="px-4 py-3">
                        <StatusBadge status={q.status} />
                      </td>
                      <td className="px-4 py-3 text-xs text-slate-500">
                        {new Date(q.valid_until).toLocaleString()}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </DataState>
        </>
      )}

      {tab === 'payments' && (
        <DataState
          isLoading={paymentsQuery.isLoading}
          isError={paymentsQuery.isError}
          error={paymentsQuery.error ? extractErrorMessage(paymentsQuery.error) : undefined}
          isEmpty={payments.length === 0}
          emptyMessage="No payments recorded."
        >
          <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
            <table className="min-w-full divide-y divide-slate-200 text-sm">
              <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                <tr>
                  <th className="px-4 py-3">Service / Booking</th>
                  <th className="px-4 py-3">Amount</th>
                  <th className="px-4 py-3">Method</th>
                  <th className="px-4 py-3">Status</th>
                  <th className="px-4 py-3">Reference</th>
                  <th className="px-4 py-3">Paid At</th>
                  <th className="px-4 py-3 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {payments.map((p) => (
                  <tr key={p.id} className="hover:bg-slate-50/60">
                    <td className="px-4 py-3">
                      <p className="font-semibold text-slate-900">{p.service_name}</p>
                      <p className="font-mono text-[11px] text-slate-500">{p.booking_id}</p>
                    </td>
                    <td className="px-4 py-3 font-semibold text-slate-900">
                      {p.currency} {p.amount}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-700">
                      {p.payment_method}{' '}
                      {p.is_demo && (
                        <span className="ml-1 rounded bg-amber-100 px-1.5 py-0.5 text-[10px] font-bold text-amber-800">
                          DEMO
                        </span>
                      )}
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={p.status} />
                    </td>
                    <td className="px-4 py-3 font-mono text-xs text-slate-600">
                      {p.transaction_reference || '—'}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-500">
                      {p.paid_at ? new Date(p.paid_at).toLocaleString() : 'Pending'}
                    </td>
                    <td className="px-4 py-3 text-right">
                      {p.status === 'PAID' && (
                        <button
                          type="button"
                          onClick={() => {
                            setRefundReason('');
                            setRefundBookingId(p.booking_id);
                          }}
                          className="inline-flex items-center gap-1 rounded-lg border border-rose-200 bg-rose-50 px-2.5 py-1 text-xs font-semibold text-rose-700 cursor-pointer"
                        >
                          <RotateCcw className="h-3 w-3" /> Refund
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </DataState>
      )}

      <Modal
        open={Boolean(markPaidTarget)}
        title={`Authorize & Mark Paid — ${markPaidTarget?.technician_name ?? ''}`}
        onClose={() => setMarkPaidTarget(null)}
      >
        <div className="space-y-3">
          <p className="text-xs text-slate-600">
            Net Payable: <strong>NPR {markPaidTarget?.net_payable_amount}</strong>. Only confirm after
            bank or digital wallet transfer completes.
          </p>
          <input
            placeholder="Bank / eSewa / Khalti Transaction Reference *"
            value={txRef}
            onChange={(e) => setTxRef(e.target.value)}
            className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
          />
          <input
            placeholder="Notes (optional)"
            value={txNotes}
            onChange={(e) => setTxNotes(e.target.value)}
            className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
          />
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setMarkPaidTarget(null)}
              className="rounded-xl border border-hairline px-4 py-2 text-xs font-semibold"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={!txRef.trim() || markPaidMutation.isPending}
              onClick={() => markPaidMutation.mutate()}
              className="rounded-xl bg-primary px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              Confirm Payout Paid
            </button>
          </div>
        </div>
      </Modal>

      <Modal
        open={Boolean(markFailedTarget)}
        title="Record Payout Failure"
        onClose={() => setMarkFailedTarget(null)}
      >
        <div className="space-y-3">
          <textarea
            rows={2}
            placeholder="Failure reason (e.g., Bank account number mismatch) *"
            value={failReason}
            onChange={(e) => setFailReason(e.target.value)}
            className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
          />
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setMarkFailedTarget(null)}
              className="rounded-xl border border-hairline px-4 py-2 text-xs font-semibold"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={!failReason.trim() || markFailedMutation.isPending}
              onClick={() => markFailedMutation.mutate()}
              className="rounded-xl bg-rose-600 px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              Mark Failed
            </button>
          </div>
        </div>
      </Modal>

      <Modal
        open={Boolean(refundBookingId)}
        title="Issue Customer Refund & Reverse Earning"
        onClose={() => setRefundBookingId(null)}
      >
        <div className="space-y-3">
          <textarea
            rows={2}
            placeholder="Refund reason *"
            value={refundReason}
            onChange={(e) => setRefundReason(e.target.value)}
            className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
          />
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setRefundBookingId(null)}
              className="rounded-xl border border-hairline px-4 py-2 text-xs font-semibold"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={!refundReason.trim() || refundMutation.isPending}
              onClick={() => refundMutation.mutate()}
              className="rounded-xl bg-rose-600 px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              Confirm Refund
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
