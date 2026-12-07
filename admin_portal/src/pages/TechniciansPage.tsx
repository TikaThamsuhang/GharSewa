import { useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { FileText, Search, ShieldCheck, ShieldOff, XCircle } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatusBadge } from '../components/ui';
import type { AdminTechnician } from '../types/admin';

const STATUS_TABS = [
  { key: '', label: 'All' },
  { key: 'PENDING_VERIFICATION', label: 'Pending' },
  { key: 'VERIFIED', label: 'Verified' },
  { key: 'REJECTED', label: 'Rejected' },
  { key: 'SUSPENDED', label: 'Suspended' },
] as const;

type DecisionTarget = {
  tech: AdminTechnician;
  decision: 'VERIFIED' | 'REJECTED' | 'SUSPENDED';
};

export function TechniciansPage() {
  const queryClient = useQueryClient();
  const [statusFilter, setStatusFilter] = useState<string>('');
  const [search, setSearch] = useState('');

  const [decisionTarget, setDecisionTarget] = useState<DecisionTarget | null>(null);
  const [reason, setReason] = useState('');
  const [decisionError, setDecisionError] = useState<string | null>(null);

  const [docModalTech, setDocModalTech] = useState<AdminTechnician | null>(null);
  const [docUrl, setDocUrl] = useState<string | null>(null);
  const [docMime, setDocMime] = useState<string>('');
  const [docLoading, setDocLoading] = useState(false);
  const [docError, setDocError] = useState<string | null>(null);

  const techQuery = useQuery({
    queryKey: ['admin-technicians', statusFilter, search],
    queryFn: () =>
      adminApi.getTechnicians({
        verification_status: statusFilter || undefined,
        search: search.trim() || undefined,
      }),
  });

  const decisionMutation = useMutation({
    mutationFn: ({
      id,
      decision,
      note,
    }: {
      id: string;
      decision: 'VERIFIED' | 'REJECTED' | 'SUSPENDED';
      note: string;
    }) => adminApi.verifyDecision(id, decision, note),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-technicians'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-verification-logs'] }),
      ]);
      setDecisionTarget(null);
      setReason('');
      setDecisionError(null);
    },
    onError: (err) => {
      setDecisionError(extractErrorMessage(err));
    },
  });

  useEffect(() => {
    return () => {
      if (docUrl) {
        URL.revokeObjectURL(docUrl);
      }
    };
  }, [docUrl]);

  const openDocumentPreview = async (tech: AdminTechnician) => {
    if (docUrl) {
      URL.revokeObjectURL(docUrl);
      setDocUrl(null);
    }
    setDocModalTech(tech);
    setDocMime('');
    setDocError(null);
    setDocLoading(true);
    try {
      const blob = await adminApi.fetchIdDocumentBlob(tech.id);
      const url = URL.createObjectURL(blob);
      setDocMime(blob.type);
      setDocUrl(url);
    } catch (err) {
      setDocError(extractErrorMessage(err));
    } finally {
      setDocLoading(false);
    }
  };

  const closeDocModal = () => {
    if (docUrl) {
      URL.revokeObjectURL(docUrl);
    }
    setDocUrl(null);
    setDocMime('');
    setDocError(null);
    setDocModalTech(null);
  };

  const handleConfirmDecision = () => {
    if (!decisionTarget) return;
    if (decisionTarget.decision !== 'VERIFIED' && !reason.trim()) {
      setDecisionError('A reason is required when rejecting or suspending a technician.');
      return;
    }
    decisionMutation.mutate({
      id: decisionTarget.tech.id,
      decision: decisionTarget.decision,
      note: reason.trim(),
    });
  };

  const technicians = techQuery.data ?? [];

  return (
    <div>
      <PageHeader
        title="Technician Verification Queue"
        subtitle="Inspect submitted ID documents, service offerings, and approve, reject, or suspend technician accounts."
      />

      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-5">
        <div className="flex flex-wrap gap-1.5">
          {STATUS_TABS.map((tab) => (
            <button
              key={tab.key || 'ALL'}
              type="button"
              onClick={() => setStatusFilter(tab.key)}
              className={`rounded-full px-3.5 py-1.5 text-xs font-semibold transition-colors cursor-pointer ${
                statusFilter === tab.key
                  ? 'bg-hearth text-white'
                  : 'bg-white border border-hairline text-slate-700 hover:bg-surface-soft'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>

        <div className="relative w-full sm:w-72">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search name, phone, ID..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full rounded-xl border border-hairline bg-white pl-9 pr-3 py-1.5 text-sm focus:border-primary focus:outline-none"
          />
        </div>
      </div>

      <DataState
        isLoading={techQuery.isLoading}
        isError={techQuery.isError}
        error={techQuery.error ? extractErrorMessage(techQuery.error) : undefined}
        isEmpty={technicians.length === 0}
        emptyMessage="No technicians match the selected filter."
      >
        <div className="space-y-4">
          {technicians.map((tech) => (
            <div
              key={tech.id}
              className="rounded-2xl border border-hairline bg-white p-5"
            >
              <div className="flex flex-col lg:flex-row lg:items-start justify-between gap-4">
                <div className="space-y-2 min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2.5">
                    <h3 className="font-display text-base font-bold text-hearth">{tech.full_name}</h3>
                    <StatusBadge status={tech.verification_status} />
                    {!tech.user_is_active && <StatusBadge status="SUSPENDED" />}
                  </div>

                  <p className="text-sm text-slate-600">
                    {tech.phone_number}
                    {tech.email ? ` • ${tech.email}` : ''} • {tech.years_experience} yrs exp •
                    Rating {tech.average_rating} ({tech.total_reviews} reviews)
                  </p>

                  {tech.bio && <p className="text-sm text-slate-700">{tech.bio}</p>}

                  <div className="flex flex-wrap gap-4 pt-1 text-xs text-slate-600">
                    <div>
                      <span className="font-semibold text-slate-800">ID Document:</span>{' '}
                      {tech.id_document_type || 'N/A'} — {tech.id_document_number || 'Not provided'}
                    </div>
                    <div>
                      <span className="font-semibold text-slate-800">Services:</span>{' '}
                      {tech.services.length > 0
                        ? tech.services.map((s) => s.service_name).join(', ')
                        : 'None'}
                    </div>
                    <div>
                      <span className="font-semibold text-slate-800">Areas:</span>{' '}
                      {tech.service_areas.length > 0
                        ? tech.service_areas
                            .map((a) => `${a.city}, ${a.district}`)
                            .join(' | ')
                        : 'None'}
                    </div>
                  </div>

                  {tech.verification_note && (
                    <div className="mt-2 rounded-lg bg-slate-50 border border-slate-200 px-3 py-2 text-xs text-slate-700">
                      <span className="font-semibold">Admin Note:</span> {tech.verification_note}
                    </div>
                  )}
                </div>

                <div className="flex flex-wrap lg:flex-col gap-2 shrink-0">
                  <button
                    type="button"
                    disabled={!tech.has_id_document}
                    onClick={() => void openDocumentPreview(tech)}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-50 disabled:opacity-40 cursor-pointer"
                  >
                    <FileText className="h-3.5 w-3.5" />
                    {tech.has_id_document ? 'View ID Document' : 'No ID Uploaded'}
                  </button>

                  {tech.verification_status !== 'VERIFIED' && (
                    <button
                      type="button"
                      onClick={() => {
                        setDecisionError(null);
                        setReason('');
                        setDecisionTarget({ tech, decision: 'VERIFIED' });
                      }}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-emerald-600 hover:bg-emerald-700 px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                    >
                      <ShieldCheck className="h-3.5 w-3.5" />
                      Approve / Verify
                    </button>
                  )}

                  {tech.verification_status !== 'REJECTED' && (
                    <button
                      type="button"
                      onClick={() => {
                        setDecisionError(null);
                        setReason('');
                        setDecisionTarget({ tech, decision: 'REJECTED' });
                      }}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-red-300 bg-red-50 hover:bg-red-100 px-3 py-1.5 text-xs font-semibold text-red-700 cursor-pointer"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      Reject
                    </button>
                  )}

                  {tech.verification_status !== 'SUSPENDED' && (
                    <button
                      type="button"
                      onClick={() => {
                        setDecisionError(null);
                        setReason('');
                        setDecisionTarget({ tech, decision: 'SUSPENDED' });
                      }}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-amber-300 bg-amber-50 hover:bg-amber-100 px-3 py-1.5 text-xs font-semibold text-amber-800 cursor-pointer"
                    >
                      <ShieldOff className="h-3.5 w-3.5" />
                      Suspend
                    </button>
                  )}
                </div>
              </div>
            </div>
          ))}
        </div>
      </DataState>

      <Modal
        open={Boolean(decisionTarget)}
        title={
          decisionTarget
            ? `${decisionTarget.decision === 'VERIFIED' ? 'Verify' : decisionTarget.decision === 'REJECTED' ? 'Reject' : 'Suspend'} Technician: ${decisionTarget.tech.full_name}`
            : ''
        }
        onClose={() => setDecisionTarget(null)}
      >
        <div className="space-y-4">
          {decisionError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {decisionError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Verification Note / Reason{' '}
              {decisionTarget?.decision !== 'VERIFIED' ? '(required)' : '(optional)'}
            </label>
            <textarea
              rows={3}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="Enter clear decision reason for the audit trail..."
              className="w-full rounded-lg border border-slate-300 p-2.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setDecisionTarget(null)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={decisionMutation.isPending}
              onClick={handleConfirmDecision}
              className="rounded-lg bg-primary hover:bg-primary-dark disabled:opacity-60 px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {decisionMutation.isPending ? 'Saving...' : 'Confirm Decision'}
            </button>
          </div>
        </div>
      </Modal>

      <Modal
        open={Boolean(docModalTech)}
        title={`ID Document — ${docModalTech?.full_name ?? ''}`}
        onClose={closeDocModal}
      >
        {docLoading && (
          <div className="py-12 text-center text-sm text-slate-500">
            Fetching protected document...
          </div>
        )}
        {docError && (
          <div className="rounded-lg border border-red-200 bg-red-50 p-4 text-sm text-red-700">
            {docError}
          </div>
        )}
        {!docLoading && !docError && docUrl && (
          <div className="space-y-3">
            <p className="text-xs text-slate-500">
              {docModalTech?.id_document_type} • {docModalTech?.id_document_number}
            </p>
            {docMime.includes('pdf') ? (
              <iframe
                src={docUrl}
                title="Technician ID PDF"
                className="w-full h-[65vh] rounded-lg border border-slate-200"
              />
            ) : (
              <img
                src={docUrl}
                alt="Technician ID Document"
                className="max-h-[65vh] w-auto mx-auto rounded-lg border border-slate-200 object-contain"
              />
            )}
          </div>
        )}
      </Modal>
    </div>
  );
}
