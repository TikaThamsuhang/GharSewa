import { Link } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { RefreshCw, ArrowRight } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, PageHeader, StatCard } from '../components/ui';

export function DashboardPage() {
  const statsQuery = useQuery({
    queryKey: ['admin-stats'],
    queryFn: adminApi.getStats,
  });

  const stats = statsQuery.data;

  return (
    <div>
      <PageHeader
        title="Operations Overview"
        subtitle="Live platform metrics across customers, technicians, bookings, disputes, and confirmed payments."
        action={
          <button
            type="button"
            onClick={() => void statsQuery.refetch()}
            disabled={statsQuery.isFetching}
            className="inline-flex items-center gap-2 rounded-xl border border-hairline bg-white px-3.5 py-2 text-sm font-semibold text-hearth hover:bg-surface-soft disabled:opacity-60 cursor-pointer transition-colors"
          >
            <RefreshCw className={`h-4 w-4 ${statsQuery.isFetching ? 'animate-spin' : ''}`} />
            Refresh
          </button>
        }
      />

      <DataState
        isLoading={statsQuery.isLoading}
        isError={statsQuery.isError}
        error={statsQuery.error ? extractErrorMessage(statsQuery.error) : undefined}
        isEmpty={!stats}
      >
        {stats && (
          <div className="space-y-6">
            <section>
              <h2 className="text-xs font-semibold uppercase tracking-wider text-slate-500 mb-3">
                Action Queues
              </h2>
              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                <StatCard
                  label="Pending Verifications"
                  value={stats.technicians.pending_verification}
                  hint={`${stats.technicians.verified} verified • ${stats.technicians.suspended} suspended`}
                  accent="amber"
                />
                <StatCard
                  label="Disputed Bookings"
                  value={stats.bookings.disputed}
                  hint={`${stats.bookings.active} active • ${stats.bookings.requested} requested`}
                  accent="red"
                />
                <StatCard
                  label="Open / In-Review Complaints"
                  value={stats.complaints.open + stats.complaints.in_review}
                  hint={`${stats.complaints.open} open • ${stats.complaints.in_review} in review`}
                  accent="amber"
                />
                <StatCard
                  label="Confirmed Revenue (NPR)"
                  value={`NPR ${Number(stats.payments.total_confirmed_npr || 0).toLocaleString()}`}
                  hint={
                    stats.financial
                      ? `5% Commission: NPR ${Number(stats.financial.total_gharsewa_commission_npr || 0).toLocaleString()} • Pending Payouts: ${stats.financial.payouts.pending_count}`
                      : `${stats.payments.paid_count} paid transactions`
                  }
                  accent="teal"
                />
              </div>
            </section>

            <section>
              <h2 className="text-xs font-semibold uppercase tracking-wider text-slate-500 mb-3">
                Platform Breakdown
              </h2>
              <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                <div className="rounded-2xl border border-hairline bg-white p-5">
                  <div className="flex items-center justify-between mb-3">
                    <h3 className="font-display text-sm font-bold text-hearth">Users</h3>
                    <Link
                      to="/users"
                      className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
                    >
                      Manage <ArrowRight className="h-3.5 w-3.5" />
                    </Link>
                  </div>
                  <dl className="space-y-2 text-sm tabular-nums">
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Total Users</dt>
                      <dd className="font-semibold text-slate-900">{stats.users.total}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Customers</dt>
                      <dd className="font-semibold text-slate-900">{stats.users.customers}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Technicians</dt>
                      <dd className="font-semibold text-slate-900">{stats.users.technicians}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Support Staff</dt>
                      <dd className="font-semibold text-primary">{stats.users.support_staff ?? 0}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Active Business Model</dt>
                      <dd className="font-semibold text-hearth">{stats.business_model ?? 'MANAGED'}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Suspended Accounts</dt>
                      <dd className="font-semibold text-rose-600">{stats.users.suspended}</dd>
                    </div>
                  </dl>
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5">
                  <div className="flex items-center justify-between mb-3">
                    <h3 className="font-display text-sm font-bold text-hearth">Technicians</h3>
                    <Link
                      to="/technicians"
                      className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
                    >
                      Review Queue <ArrowRight className="h-3.5 w-3.5" />
                    </Link>
                  </div>
                  <dl className="space-y-2 text-sm tabular-nums">
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Total Profiles</dt>
                      <dd className="font-semibold text-slate-900">{stats.technicians.total}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Pending Review</dt>
                      <dd className="font-semibold text-accent">
                        {stats.technicians.pending_verification}
                      </dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Verified</dt>
                      <dd className="font-semibold text-emerald-700">{stats.technicians.verified}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Rejected / Suspended</dt>
                      <dd className="font-semibold text-slate-700">
                        {stats.technicians.rejected + stats.technicians.suspended}
                      </dd>
                    </div>
                  </dl>
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5">
                  <div className="flex items-center justify-between mb-3">
                    <h3 className="font-display text-sm font-bold text-hearth">Bookings &amp; Support</h3>
                    <Link
                      to="/bookings"
                      className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
                    >
                      View All <ArrowRight className="h-3.5 w-3.5" />
                    </Link>
                  </div>
                  <dl className="space-y-2 text-sm tabular-nums">
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Total Bookings</dt>
                      <dd className="font-semibold text-slate-900">{stats.bookings.total}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Completed</dt>
                      <dd className="font-semibold text-emerald-700">{stats.bookings.completed}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Cancelled</dt>
                      <dd className="font-semibold text-slate-700">{stats.bookings.cancelled}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-slate-500">Resolved Complaints</dt>
                      <dd className="font-semibold text-slate-900">
                        {stats.complaints.resolved} / {stats.complaints.total}
                      </dd>
                    </div>
                  </dl>
                </div>
              </div>
            </section>
          </div>
        )}
      </DataState>
    </div>
  );
}
