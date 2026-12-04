import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, PageHeader, StatusBadge } from '../components/ui';

export function QuotationsPaymentsPage() {
  const [tab, setTab] = useState<'quotations' | 'payments'>('quotations');
  const [quoteStatus, setQuoteStatus] = useState('');

  const quotesQuery = useQuery({
    queryKey: ['admin-quotations', quoteStatus],
    queryFn: () => adminApi.getQuotations({ status: quoteStatus || undefined }),
  });

  const paymentsQuery = useQuery({
    queryKey: ['admin-payments'],
    queryFn: adminApi.getPayments,
  });

  const quotes = quotesQuery.data ?? [];
  const payments = paymentsQuery.data ?? [];

  return (
    <div>
      <PageHeader
        title="Quotations & Payments Ledger"
        subtitle="Audit versioned technician quotes alongside cash and confirmed platform settlements."
      />

      <div className="flex gap-2 mb-5">
        <button
          type="button"
          onClick={() => setTab('quotations')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'quotations'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Quotations ({quotes.length})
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
          Payments ({payments.length})
        </button>
      </div>

      {tab === 'quotations' ? (
        <>
          <div className="mb-4">
            <select
              value={quoteStatus}
              onChange={(e) => setQuoteStatus(e.target.value)}
              className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
            >
              <option value="">All Quotation Statuses</option>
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
            emptyMessage="No quotations recorded."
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
                        <p>Tech: {q.technician_name}</p>
                      </td>
                      <td className="px-4 py-3 font-mono text-xs">v{q.version}</td>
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
      ) : (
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
                    <td className="px-4 py-3 text-xs text-slate-700">{p.payment_method}</td>
                    <td className="px-4 py-3">
                      <StatusBadge status={p.status} />
                    </td>
                    <td className="px-4 py-3 font-mono text-xs text-slate-600">
                      {p.transaction_reference || '—'}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-500">
                      {p.paid_at ? new Date(p.paid_at).toLocaleString() : 'Pending'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </DataState>
      )}
    </div>
  );
}
