import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Eye, EyeOff, Star } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatusBadge } from '../components/ui';
import type { AdminReview } from '../types/admin';

export function ReviewsAuditPage() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<'reviews' | 'audit' | 'verification'>('reviews');
  const [modTarget, setModTarget] = useState<AdminReview | null>(null);
  const [modReason, setModReason] = useState('');
  const [modError, setModError] = useState<string | null>(null);

  const reviewsQuery = useQuery({
    queryKey: ['admin-reviews'],
    queryFn: adminApi.getReviews,
  });

  const auditQuery = useQuery({
    queryKey: ['admin-audit-logs'],
    queryFn: adminApi.getAuditLogs,
  });

  const verificationLogsQuery = useQuery({
    queryKey: ['admin-verification-logs'],
    queryFn: adminApi.getVerificationLogs,
  });

  const moderateMutation = useMutation({
    mutationFn: ({
      id,
      is_visible,
      reason,
    }: {
      id: string;
      is_visible: boolean;
      reason: string;
    }) => adminApi.toggleReviewVisibility(id, is_visible, reason),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-reviews'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-audit-logs'] }),
      ]);
      setModTarget(null);
      setModReason('');
      setModError(null);
    },
    onError: (err) => setModError(extractErrorMessage(err)),
  });

  const reviews = reviewsQuery.data ?? [];
  const auditLogs = auditQuery.data ?? [];
  const verificationLogs = verificationLogsQuery.data ?? [];

  return (
    <div>
      <PageHeader
        title="Review Moderation & Audit Logs"
        subtitle="Moderate customer reviews and inspect immutable admin and technician verification audit trails."
      />

      <div className="flex flex-wrap gap-2 mb-5">
        <button
          type="button"
          onClick={() => setTab('reviews')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'reviews'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Reviews ({reviews.length})
        </button>
        <button
          type="button"
          onClick={() => setTab('audit')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'audit'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Admin Audit Logs ({auditLogs.length})
        </button>
        <button
          type="button"
          onClick={() => setTab('verification')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'verification'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Verification Logs ({verificationLogs.length})
        </button>
      </div>

      {tab === 'reviews' && (
        <DataState
          isLoading={reviewsQuery.isLoading}
          isError={reviewsQuery.isError}
          error={reviewsQuery.error ? extractErrorMessage(reviewsQuery.error) : undefined}
          isEmpty={reviews.length === 0}
          emptyMessage="No reviews submitted yet."
        >
          <div className="space-y-3">
            {reviews.map((r) => (
              <div
                key={r.id}
                className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs flex flex-col sm:flex-row sm:items-center justify-between gap-4"
              >
                <div className="space-y-1">
                  <div className="flex items-center gap-2">
                    <span className="inline-flex items-center gap-1 rounded bg-amber-50 px-2 py-0.5 text-xs font-bold text-amber-700">
                      <Star className="h-3.5 w-3.5 fill-amber-400 text-amber-500" />
                      {r.rating}/5
                    </span>
                    <span className="font-semibold text-sm text-slate-900">
                      {r.service_name}
                    </span>
                    <StatusBadge status={r.is_visible ? 'ACTIVE' : 'HIDDEN'} />
                  </div>
                  <p className="text-xs text-slate-500">
                    {r.customer_name} &rarr; {r.technician_name} &bull;{' '}
                    {new Date(r.created_at).toLocaleString()}
                  </p>
                  {r.comment && <p className="text-sm text-slate-700 pt-1">{r.comment}</p>}
                </div>

                <button
                  type="button"
                  onClick={() => {
                    setModError(null);
                    setModReason('');
                    setModTarget(r);
                  }}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-50 shrink-0 cursor-pointer"
                >
                  {r.is_visible ? (
                    <>
                      <EyeOff className="h-3.5 w-3.5" /> Hide Review
                    </>
                  ) : (
                    <>
                      <Eye className="h-3.5 w-3.5" /> Restore Review
                    </>
                  )}
                </button>
              </div>
            ))}
          </div>
        </DataState>
      )}

      {tab === 'audit' && (
        <DataState
          isLoading={auditQuery.isLoading}
          isError={auditQuery.isError}
          error={auditQuery.error ? extractErrorMessage(auditQuery.error) : undefined}
          isEmpty={auditLogs.length === 0}
          emptyMessage="No admin audit entries yet."
        >
          <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
            <table className="min-w-full divide-y divide-slate-200 text-sm">
              <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                <tr>
                  <th className="px-4 py-3">Timestamp</th>
                  <th className="px-4 py-3">Actor</th>
                  <th className="px-4 py-3">Action</th>
                  <th className="px-4 py-3">Target</th>
                  <th className="px-4 py-3">Summary</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {auditLogs.map((log) => (
                  <tr key={log.id} className="hover:bg-slate-50/60">
                    <td className="px-4 py-3 text-xs text-slate-500 whitespace-nowrap">
                      {new Date(log.created_at).toLocaleString()}
                    </td>
                    <td className="px-4 py-3 text-xs font-medium text-slate-800">
                      {log.actor_name || 'System'}
                    </td>
                    <td className="px-4 py-3 font-mono text-xs text-primary-dark">
                      {log.action}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-600">
                      {log.target_type} ({log.target_id.slice(0, 8)}...)
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-700">{log.summary}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </DataState>
      )}

      {tab === 'verification' && (
        <DataState
          isLoading={verificationLogsQuery.isLoading}
          isError={verificationLogsQuery.isError}
          error={
            verificationLogsQuery.error
              ? extractErrorMessage(verificationLogsQuery.error)
              : undefined
          }
          isEmpty={verificationLogs.length === 0}
          emptyMessage="No technician verification logs recorded."
        >
          <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
            <table className="min-w-full divide-y divide-slate-200 text-sm">
              <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                <tr>
                  <th className="px-4 py-3">Timestamp</th>
                  <th className="px-4 py-3">Technician</th>
                  <th className="px-4 py-3">Actor</th>
                  <th className="px-4 py-3">Transition</th>
                  <th className="px-4 py-3">Reason</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {verificationLogs.map((log) => (
                  <tr key={log.id} className="hover:bg-slate-50/60">
                    <td className="px-4 py-3 text-xs text-slate-500 whitespace-nowrap">
                      {new Date(log.created_at).toLocaleString()}
                    </td>
                    <td className="px-4 py-3 font-medium text-slate-900">
                      {log.technician_name}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-700">
                      {log.actor_name || 'System'}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-700">
                      {log.from_status} &rarr; {log.to_status}
                    </td>
                    <td className="px-4 py-3 text-xs text-slate-600">{log.reason || '—'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </DataState>
      )}

      <Modal
        open={Boolean(modTarget)}
        title={
          modTarget
            ? `${modTarget.is_visible ? 'Hide' : 'Restore'} Review`
            : ''
        }
        onClose={() => setModTarget(null)}
      >
        <div className="space-y-4">
          {modError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {modError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Moderation Reason
            </label>
            <textarea
              rows={3}
              value={modReason}
              onChange={(e) => setModReason(e.target.value)}
              placeholder="Reason for changing review visibility..."
              className="w-full rounded-lg border border-slate-300 p-2.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setModTarget(null)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={moderateMutation.isPending}
              onClick={() => {
                if (!modTarget) return;
                moderateMutation.mutate({
                  id: modTarget.id,
                  is_visible: !modTarget.is_visible,
                  reason: modReason.trim(),
                });
              }}
              className="rounded-lg bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {moderateMutation.isPending ? 'Saving...' : 'Confirm'}
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
