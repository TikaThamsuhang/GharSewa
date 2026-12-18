import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowRight, RefreshCw, Search, ShieldAlert } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, PageHeader, StatCard, StatusBadge } from '../components/ui';

export function ComplaintsPage() {
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('');

  const complaintsQuery = useQuery({
    queryKey: ['support-complaints'],
    queryFn: adminApi.getComplaints,
  });

  const complaints = useMemo(() => complaintsQuery.data ?? [], [complaintsQuery.data]);
  const openCount = complaints.filter((c) => c.status === 'OPEN' || c.status === 'IN_REVIEW').length;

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
    <div className="space-y-6">
      <PageHeader
        title="Complaints & Disputes"
        subtitle="Track customer complaints, review details inside the booking workspace, and escalate serious disputes to Admin."
        action={
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => void complaintsQuery.refetch()}
              className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
            >
              <RefreshCw className={`h-3.5 w-3.5 ${complaintsQuery.isFetching ? 'animate-spin' : ''}`} />
              Refresh
            </button>
            <Link
              to="/?queue=DISPUTED"
              className="inline-flex items-center gap-1.5 rounded-xl bg-rose-600 hover:bg-rose-700 px-3.5 py-2 text-xs font-semibold text-white"
            >
              <ShieldAlert className="h-3.5 w-3.5" /> View Disputed Bookings
            </Link>
          </div>
        }
      />

      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <StatCard label="Total Complaints" value={complaints.length} />
        <StatCard label="Open / Needs Follow-up" value={openCount} accent={openCount > 0 ? 'red' : 'teal'} />
        <StatCard
          label="Resolved / Closed"
          value={complaints.length - openCount}
          accent="teal"
        />
      </div>

      <div className="rounded-2xl border border-hairline bg-white p-4 flex flex-wrap gap-3">
        <div className="relative flex-1 min-w-56">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search by customer name, subject, or booking reference..."
            className="w-full rounded-xl border border-hairline bg-surface-soft/60 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none"
          />
        </div>
        <select
          aria-label="Filter complaint status"
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth"
        >
          <option value="">All Statuses</option>
          <option value="OPEN">Open</option>
          <option value="IN_REVIEW">In Review</option>
          <option value="RESOLVED">Resolved</option>
          <option value="CLOSED">Closed</option>
        </select>
      </div>

      <DataState
        isLoading={complaintsQuery.isLoading}
        isError={complaintsQuery.isError}
        error={complaintsQuery.error ? extractErrorMessage(complaintsQuery.error) : undefined}
        isEmpty={filtered.length === 0}
        emptyMessage="No complaints match your current filter."
      >
        <div className="space-y-3">
          {filtered.map((c) => (
            <div
              key={c.id}
              className="rounded-2xl border border-hairline bg-white p-5 transition-colors hover:border-hearth/30"
            >
              <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4">
                <div className="space-y-1.5 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="font-display text-base font-bold text-hearth">{c.subject}</h3>
                    <StatusBadge status={c.status} />
                  </div>
                  <p className="text-xs text-slate-500">
                    Submitted by <strong>{c.submitted_by_name}</strong> &bull; Booking{' '}
                    <span className="font-mono font-semibold text-primary">
                      #{c.booking_id.slice(0, 8).toUpperCase()}
                    </span>{' '}
                    &bull; {new Date(c.created_at).toLocaleString()}
                  </p>
                  <p className="text-sm text-slate-700 pt-1">{c.description}</p>
                  {c.resolution_note && (
                    <div className="mt-2 rounded-xl border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs text-emerald-800">
                      <strong>Admin Resolution Note:</strong> {c.resolution_note}
                    </div>
                  )}
                </div>

                <Link
                  to={`/bookings/${c.booking_id}`}
                  className="inline-flex items-center gap-1.5 rounded-xl bg-hearth hover:bg-primary px-3.5 py-2 text-xs font-semibold text-white shrink-0"
                >
                  Open Booking <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>
            </div>
          ))}
        </div>
      </DataState>
    </div>
  );
}
