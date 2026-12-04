import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { CheckCircle2 } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatusBadge } from '../components/ui';
import type { Complaint } from '../types/admin';

export function ComplaintsPage() {
  const queryClient = useQueryClient();
  const [selected, setSelected] = useState<Complaint | null>(null);
  const [nextStatus, setNextStatus] = useState<'IN_REVIEW' | 'RESOLVED' | 'CLOSED'>('RESOLVED');
  const [note, setNote] = useState('');
  const [formError, setFormError] = useState<string | null>(null);

  const complaintsQuery = useQuery({
    queryKey: ['admin-complaints'],
    queryFn: adminApi.getComplaints,
  });

  const resolveMutation = useMutation({
    mutationFn: ({
      id,
      status,
      resolution_note,
    }: {
      id: string;
      status: 'IN_REVIEW' | 'RESOLVED' | 'CLOSED';
      resolution_note: string;
    }) => adminApi.resolveComplaint(id, status, resolution_note),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-complaints'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
      ]);
      setSelected(null);
      setNote('');
      setFormError(null);
    },
    onError: (err) => setFormError(extractErrorMessage(err)),
  });

  const complaints = complaintsQuery.data ?? [];

  return (
    <div>
      <PageHeader
        title="Complaints Resolution"
        subtitle="Review submitted booking complaints and record official resolution notes."
      />

      <DataState
        isLoading={complaintsQuery.isLoading}
        isError={complaintsQuery.isError}
        error={complaintsQuery.error ? extractErrorMessage(complaintsQuery.error) : undefined}
        isEmpty={complaints.length === 0}
        emptyMessage="No complaints have been submitted."
      >
        <div className="space-y-3">
          {complaints.map((c) => (
            <div
              key={c.id}
              className="rounded-xl border border-slate-200 bg-white p-5 shadow-xs"
            >
              <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4">
                <div className="space-y-1.5 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="text-base font-bold text-slate-900">{c.subject}</h3>
                    <StatusBadge status={c.status} />
                  </div>
                  <p className="text-xs text-slate-500">
                    Submitted by <strong>{c.submitted_by_name}</strong> &bull; Booking{' '}
                    <code className="font-mono">{c.booking_id}</code> &bull;{' '}
                    {new Date(c.created_at).toLocaleString()}
                  </p>
                  <p className="text-sm text-slate-700 pt-1">{c.description}</p>
                  {c.resolution_note && (
                    <div className="mt-2 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs text-emerald-800">
                      <strong>Resolution Note:</strong> {c.resolution_note}
                    </div>
                  )}
                </div>

                <button
                  type="button"
                  onClick={() => {
                    setFormError(null);
                    setSelected(c);
                    setNextStatus(c.status === 'OPEN' ? 'IN_REVIEW' : 'RESOLVED');
                    setNote(c.resolution_note || '');
                  }}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-primary hover:bg-primary-dark px-3.5 py-2 text-xs font-semibold text-white shrink-0 cursor-pointer"
                >
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  Update / Resolve
                </button>
              </div>
            </div>
          ))}
        </div>
      </DataState>

      <Modal
        open={Boolean(selected)}
        title={`Update Complaint — ${selected?.subject ?? ''}`}
        onClose={() => setSelected(null)}
      >
        <div className="space-y-4">
          {formError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {formError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Status</label>
            <select
              value={nextStatus}
              onChange={(e) =>
                setNextStatus(e.target.value as 'IN_REVIEW' | 'RESOLVED' | 'CLOSED')
              }
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            >
              <option value="IN_REVIEW">IN REVIEW</option>
              <option value="RESOLVED">RESOLVED</option>
              <option value="CLOSED">CLOSED</option>
            </select>
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Resolution Note
            </label>
            <textarea
              rows={3}
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="Document investigation outcome..."
              className="w-full rounded-lg border border-slate-300 p-2.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setSelected(null)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={resolveMutation.isPending}
              onClick={() => {
                if (!selected) return;
                if (!note.trim()) {
                  setFormError('Please provide a resolution note.');
                  return;
                }
                resolveMutation.mutate({
                  id: selected.id,
                  status: nextStatus,
                  resolution_note: note.trim(),
                });
              }}
              className="rounded-lg bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {resolveMutation.isPending ? 'Saving...' : 'Save Update'}
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
