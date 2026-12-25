import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowRight, RefreshCw, Search, ShieldAlert } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { DataState, PageHeader, StatusBadge } from '../components/ui';

export function ComplaintsPage() {
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('');

  const complaintsQuery = useQuery({
    queryKey: ['support-complaints'],
    queryFn: adminApi.getComplaints,
  });

  const complaints = useMemo(() => complaintsQuery.data ?? [], [complaintsQuery.data]);
  const openCount = complaints.filter((c) => c.status === 'OPEN' || c.status === 'IN_REVIEW').length;
  const resolvedCount = complaints.length - openCount;

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return complaints.filter((c) => {
      if (statusFilter && c.status !== statusFilter) return false;
      if (!q) return true;
      return [c.subject, c.description, c.submitted_by_name, c.booking_id]
        .join(' ')
        .toLowerCase()
        .includes(q);
    });
  }, [complaints, statusFilter, search]);

  return (
    <div className="space-y-5">
      <PageHeader
        title="Complaints & Disputes"
        subtitle="Track customer complaints and review escalated disputes. Admins resolve formal disputes from the Admin Portal."
        action={
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => void complaintsQuery.refetch()}
              className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
            >
              <RefreshCw
                className={`h-3.5 w-3.5 ${complaintsQuery.isFetching ? 'animate-spin' : ''}`}
              />
              Refresh
            </button>
            <Link
              to="/?queue=DISPUTED"
              className="inline-flex items-center gap-1.5 rounded-xl bg-rose-600 hover:bg-rose-700 px-3.5 py-2 text-xs font-semibold text-white"
            >
              <ShieldAlert className="h-3.5 w-3.5" /> Disputed Bookings
            </Link>
          </div>
        }
      />

      <div className="rounded-2xl border border-hairline bg-white p-4 space-y-3">
        <div className="flex flex-wrap gap-2.5">
          <div className="relative flex-1 min-w-56">
            <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search by customer, subject, or booking #..."
              className="w-full rounded-xl border border-hairline bg-surface-soft/50 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/15"
            />
          </div>
          <select
            aria-label="Filter complaint status"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
            className="rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
          >
            <option value="">All Statuses</option>
            <option value="OPEN">Open</option>
            <option value="IN_REVIEW">In Review</option>
            <option value="RESOLVED">Resolved</option>
            <option value="CLOSED">Closed</option>
          </select>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-hairline/70 text-xs text-slate-600">
          <div className="flex flex-wrap items-center gap-4 tabular-nums">
            <span>
              Open / In Review: <strong className={openCount > 0 ? 'text-rose-600' : 'text-hearth'}>{openCount}</strong>
            </span>
            <span>
              Resolved / Closed: <strong className="text-emerald-700">{resolvedCount}</strong>
            </span>
            <span className="text-slate-400">Total: {complaints.length}</span>
          </div>
          {(search || statusFilter) && (
            <button
              type="button"
              onClick={() => {
                setSearch('');
                setStatusFilter('');
              }}
              className="font-semibold text-primary hover:underline cursor-pointer"
            >
              Reset Filters
            </button>
          )}
        </div>
      </div>

      <DataState
        isLoading={complaintsQuery.isLoading}
        isError={complaintsQuery.isError}
        error={complaintsQuery.error}
        isEmpty={filtered.length === 0}
        emptyMessage="No complaints match your current filter."
      >
        <div className="divide-y divide-hairline rounded-2xl border border-hairline bg-white overflow-hidden">
          {filtered.map((c) => {
            const isOpen = c.status === 'OPEN' || c.status === 'IN_REVIEW';
            return (
              <div
                key={c.id}
                className={`p-5 flex flex-col sm:flex-row sm:items-start justify-between gap-4 transition-colors hover:bg-canvas/70 ${
                  isOpen ? 'border-l-4 border-l-accent' : 'border-l-4 border-l-transparent'
                }`}
              >
                <div className="space-y-1.5 flex-1 min-w-0">
                  <div className="flex flex-wrap items-center gap-2">
                    <h2 className="font-display text-base font-bold text-hearth">{c.subject}</h2>
                    <StatusBadge status={c.status} />
                  </div>
                  <p className="text-xs text-slate-500">
                    {c.submitted_by_name} ·{' '}
                    <span className="font-mono font-semibold text-primary">
                      #{c.booking_id.slice(0, 8).toUpperCase()}
                    </span>{' '}
                    · {new Date(c.created_at).toLocaleString()}
                  </p>
                  <p className="text-sm text-slate-700">{c.description}</p>
                  {c.resolution_note && (
                    <div className="mt-2 rounded-xl border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs text-emerald-800">
                      <strong>Resolution:</strong> {c.resolution_note}
                    </div>
                  )}
                </div>

                <Link
                  to={`/bookings/${c.booking_id}`}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white shrink-0 transition-colors"
                >
                  Open Booking <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>
            );
          })}
        </div>
      </DataState>
    </div>
  );
}
