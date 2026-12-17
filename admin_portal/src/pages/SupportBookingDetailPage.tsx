import { useState, type FormEvent } from 'react';
import { Link, useParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  ArrowLeft,
  CalendarClock,
  CheckCircle2,
  ExternalLink,
  MessageCircle,
  PauseCircle,
  Phone,
  PlayCircle,
  Plus,
  Send,
  ShieldAlert,
  UserCheck,
  UserPlus,
} from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { useAuth } from '../auth/AuthContext';
import { DataState, PageHeader, StatusBadge } from '../components/ui';

type WorkspaceTab = 'details' | 'assignment' | 'comms' | 'estimates' | 'work';

function formatWhatsAppUrl(phone: string) {
  const digits = phone.replace(/[^\d]/g, '');
  const full = digits.startsWith('977') ? digits : `977${digits.replace(/^0+/, '')}`;
  return `https://wa.me/${full}`;
}

export function SupportBookingDetailPage() {
  const { id } = useParams<{ id: string }>();
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const bookingId = id ?? '';

  const [tab, setTab] = useState<WorkspaceTab>('details');
  const [feedback, setFeedback] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);

  // Edit details state
  const [editProblem, setEditProblem] = useState('');
  const [editLandmark, setEditLandmark] = useState('');
  const [editNotes, setEditNotes] = useState('');
  const [editInspFee, setEditInspFee] = useState('');
  const [editingInit, setEditingInit] = useState(false);

  // Assign technician state
  const [replaceReason, setReplaceReason] = useState('');

  // Comms log state
  const [commChannel, setCommChannel] = useState('WHATSAPP');
  const [commParty, setCommParty] = useState('CUSTOMER');
  const [commSummary, setCommSummary] = useState('');
  const [commNotes, setCommNotes] = useState('');

  // Estimate builder state
  const [estItems, setEstItems] = useState<
    Array<{ name: string; description: string; quantity: number; unit: string; unit_price: string }>
  >([{ name: '', description: '', quantity: 1, unit: 'pcs', unit_price: '0' }]);
  const [estLabour, setEstLabour] = useState('0');
  const [estAdditional, setEstAdditional] = useState('0');
  const [estAdditionalDesc, setEstAdditionalDesc] = useState('');
  const [estMessage, setEstMessage] = useState('');
  const [estTerms, setEstTerms] = useState('');
  const [estIsChangeOrder, setEstIsChangeOrder] = useState(false);

  // Appointment & Hold / Complaint state
  const [apptLocal, setApptLocal] = useState('');
  const [holdReason, setHoldReason] = useState('');
  const [complaintSubject, setComplaintSubject] = useState('');
  const [complaintDesc, setComplaintDesc] = useState('');

  const invalidateAll = async () => {
    await Promise.all([
      queryClient.invalidateQueries({ queryKey: ['support-booking', bookingId] }),
      queryClient.invalidateQueries({ queryKey: ['support-booking-history', bookingId] }),
      queryClient.invalidateQueries({ queryKey: ['support-booking-quotes', bookingId] }),
      queryClient.invalidateQueries({ queryKey: ['support-eligible-techs', bookingId] }),
      queryClient.invalidateQueries({ queryKey: ['support-assignments', bookingId] }),
      queryClient.invalidateQueries({ queryKey: ['support-bookings'] }),
      queryClient.invalidateQueries({ queryKey: ['support-dashboard'] }),
    ]);
  };

  const bookingQuery = useQuery({
    queryKey: ['support-booking', bookingId],
    queryFn: () => adminApi.getBookingDetail(bookingId),
    enabled: Boolean(bookingId),
  });
  const historyQuery = useQuery({
    queryKey: ['support-booking-history', bookingId],
    queryFn: () => adminApi.getBookingHistory(bookingId),
    enabled: Boolean(bookingId),
  });
  const quotesQuery = useQuery({
    queryKey: ['support-booking-quotes', bookingId],
    queryFn: () => adminApi.getBookingQuotations(bookingId),
    enabled: Boolean(bookingId),
  });
  const eligibleQuery = useQuery({
    queryKey: ['support-eligible-techs', bookingId],
    queryFn: () => adminApi.getEligibleTechnicians(bookingId),
    enabled: Boolean(bookingId),
  });
  const assignmentsQuery = useQuery({
    queryKey: ['support-assignments', bookingId],
    queryFn: () => adminApi.getAssignmentHistory(bookingId),
    enabled: Boolean(bookingId),
  });

  const runAction = useMutation({
    mutationFn: async (fn: () => Promise<unknown>) => fn(),
    onSuccess: async () => {
      await invalidateAll();
    },
    onError: (err) => setFeedback({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const b = bookingQuery.data;
  if (b && !editingInit) {
    setEditProblem(b.problem_name || '');
    setEditLandmark(b.location_landmark || '');
    setEditNotes(b.customer_notes || '');
    setEditInspFee(b.inspection_fee || '0.00');
    setEditingInit(true);
  }

  const doAction = (fn: () => Promise<unknown>, okText: string) => {
    setFeedback(null);
    runAction.mutate(async () => {
      await fn();
      setFeedback({ kind: 'ok', text: okText });
    });
  };

  const submitEstimate = (e: FormEvent) => {
    e.preventDefault();
    const cleanedItems = estItems
      .filter((i) => i.name.trim())
      .map((i) => {
        const total = ((Number(i.quantity) || 1) * (Number(i.unit_price) || 0)).toFixed(2);
        return {
          name: i.name.trim(),
          description: i.description.trim(),
          quantity: Number(i.quantity) || 1,
          unit: i.unit.trim() || 'pcs',
          unit_price: (Number(i.unit_price) || 0).toFixed(2),
          total,
        };
      });
    const matTotal = cleanedItems.reduce((s, x) => s + Number(x.total), 0);
    const validUntil = new Date(Date.now() + 48 * 3600 * 1000).toISOString();
    doAction(
      () =>
        adminApi.createPriceEstimate(bookingId, {
          labour_cost: (Number(estLabour) || 0).toFixed(2),
          material_cost: matTotal.toFixed(2),
          additional_cost: (Number(estAdditional) || 0).toFixed(2),
          additional_charge_description: estAdditionalDesc.trim(),
          items: cleanedItems,
          description: estMessage.trim(),
          terms_and_conditions: estTerms.trim(),
          is_change_order: estIsChangeOrder,
          valid_until: validUntil,
        }),
      'Price Estimate saved as DRAFT. Review and click Send to Customer.',
    );
  };

  return (
    <div>
      <div className="mb-4">
        <Link
          to="/support"
          className="inline-flex items-center gap-1.5 text-xs font-semibold text-primary hover:underline"
        >
          <ArrowLeft className="h-3.5 w-3.5" /> Back to Support Queue
        </Link>
      </div>

      <DataState
        isLoading={bookingQuery.isLoading}
        isError={bookingQuery.isError}
        error={bookingQuery.error ? extractErrorMessage(bookingQuery.error) : undefined}
        isEmpty={!b}
      >
        {b && (
          <>
            <PageHeader
              title={`${b.service_name} (#${b.id.slice(0, 8).toUpperCase()})`}
              subtitle={`Channel: ${b.source_channel || 'APP'} • Type: ${b.booking_type} • Owner: ${
                b.assigned_support_name || 'Unclaimed'
              }`}
              action={
                <div className="flex flex-wrap items-center gap-2">
                  <StatusBadge status={b.status} />
                  {b.assigned_support_id !== user?.id ? (
                    <button
                      type="button"
                      onClick={() =>
                        doAction(
                          () => adminApi.supportClaimBooking(b.id, { takeover: true }),
                          'Booking claimed under your ownership.',
                        )
                      }
                      className="inline-flex items-center gap-1.5 rounded-xl bg-hearth px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                    >
                      <UserCheck className="h-3.5 w-3.5" /> Claim / Take Over
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={() =>
                        doAction(
                          () => adminApi.supportClaimBooking(b.id, { release: true }),
                          'Ownership released to shared queue.',
                        )
                      }
                      className="rounded-xl border border-hairline bg-white px-3.5 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
                    >
                      Release Ownership
                    </button>
                  )}
                </div>
              }
            />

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

            <div className="flex flex-wrap gap-2 mb-5 border-b border-hairline pb-3">
              {(
                [
                  ['details', 'Customer & Service'],
                  ['assignment', 'Technician Assignment'],
                  ['comms', 'Comms & Activity Log'],
                  ['estimates', 'Price Estimates & Schedule'],
                  ['work', 'Work, Payment & Issues'],
                ] as const
              ).map(([key, label]) => (
                <button
                  key={key}
                  type="button"
                  onClick={() => setTab(key)}
                  className={`rounded-xl px-4 py-2 text-xs font-semibold cursor-pointer ${
                    tab === key
                      ? 'bg-primary text-white'
                      : 'bg-white border border-hairline text-slate-700 hover:bg-surface-soft'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>

            {tab === 'details' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                  <h3 className="font-display text-sm font-bold text-hearth">Customer Contact & Address</h3>
                  <p className="text-sm font-semibold">{b.customer_name}</p>
                  <div className="flex flex-wrap gap-2">
                    <a
                      href={`tel:${b.customer_phone}`}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-hairline px-3 py-1.5 text-xs font-semibold text-hearth hover:bg-surface-soft"
                    >
                      <Phone className="h-3.5 w-3.5 text-primary" /> Call {b.customer_phone}
                    </a>
                    <a
                      href={formatWhatsAppUrl(b.customer_phone)}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-emerald-700"
                    >
                      <MessageCircle className="h-3.5 w-3.5" /> Open WhatsApp
                    </a>
                  </div>
                  <p className="text-sm text-slate-700">
                    Address: {b.address.street_address}, {b.address.city}
                    {b.address.ward_number ? `-${b.address.ward_number}` : ''}, {b.address.district}
                  </p>
                  {b.location_landmark && (
                    <p className="text-xs text-slate-600">Landmark: {b.location_landmark}</p>
                  )}
                  {b.service_latitude && b.service_longitude && (
                    <a
                      href={`https://maps.google.com/?q=${b.service_latitude},${b.service_longitude}`}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
                    >
                      Pin: {b.service_latitude}, {b.service_longitude} <ExternalLink className="h-3 w-3" />
                    </a>
                  )}
                  {b.attachments &&
                    b.attachments.filter((a) => a.attachment_type === 'CUSTOMER_PHOTO').length > 0 && (
                      <div className="pt-2">
                        <p className="text-xs font-semibold text-slate-500 mb-2">Customer Photos</p>
                        <div className="flex flex-wrap gap-2">
                          {b.attachments
                            .filter((a) => a.attachment_type === 'CUSTOMER_PHOTO')
                            .map((att) => (
                              <a key={att.id} href={att.file} target="_blank" rel="noreferrer">
                                <img
                                  src={att.file}
                                  alt="Customer problem"
                                  className="h-20 w-20 rounded-xl object-cover border border-hairline"
                                />
                              </a>
                            ))}
                        </div>
                      </div>
                    )}
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                  <h3 className="font-display text-sm font-bold text-hearth">Edit Missing / Clarified Details</h3>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Problem Name</label>
                    <input
                      type="text"
                      value={editProblem}
                      onChange={(e) => setEditProblem(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Landmark / Directions</label>
                    <input
                      type="text"
                      value={editLandmark}
                      onChange={(e) => setEditLandmark(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Customer Notes</label>
                    <textarea
                      rows={2}
                      value={editNotes}
                      onChange={(e) => setEditNotes(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Inspection Fee (NPR)</label>
                    <input
                      type="number"
                      value={editInspFee}
                      onChange={(e) => setEditInspFee(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                  </div>
                  <button
                    type="button"
                    disabled={runAction.isPending}
                    onClick={() =>
                      doAction(
                        () =>
                          adminApi.supportUpdateBooking(b.id, {
                            problem_name: editProblem,
                            location_landmark: editLandmark,
                            customer_notes: editNotes,
                            inspection_fee: editInspFee || '0.00',
                          }),
                        'Saved booking details.',
                      )
                    }
                    className="rounded-xl bg-primary px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                  >
                    Save Clarified Details
                  </button>
                </div>
              </div>
            )}

            {tab === 'assignment' && (
              <div className="space-y-5">
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div>
                      <h3 className="font-display text-sm font-bold text-hearth">Current Technician</h3>
                      <p className="text-sm text-slate-700 mt-1">
                        {b.technician_name || 'Not assigned yet'}
                        {b.technician_phone ? ` (${b.technician_phone})` : ''}
                      </p>
                    </div>
                    <div className="flex flex-wrap gap-2">
                      {b.technician_phone && (
                        <>
                          <a
                            href={`tel:${b.technician_phone}`}
                            className="inline-flex items-center gap-1 rounded-lg border border-hairline px-3 py-1.5 text-xs font-semibold text-hearth"
                          >
                            <Phone className="h-3.5 w-3.5" /> Call Tech
                          </a>
                          <a
                            href={formatWhatsAppUrl(b.technician_phone)}
                            target="_blank"
                            rel="noreferrer"
                            className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white"
                          >
                            <MessageCircle className="h-3.5 w-3.5" /> WhatsApp Tech
                          </a>
                        </>
                      )}
                      {b.status === 'TECHNICIAN_ASSIGNED' && (
                        <>
                          <button
                            type="button"
                            onClick={() =>
                              doAction(
                                () => adminApi.recordTechAccept(b.id, 'Confirmed by phone/WhatsApp'),
                                'Recorded technician acceptance.',
                              )
                            }
                            className="rounded-lg bg-primary px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                          >
                            Record Tech Accept
                          </button>
                          <button
                            type="button"
                            onClick={() =>
                              doAction(
                                () => adminApi.recordTechDecline(b.id, 'Technician unavailable'),
                                'Recorded technician decline.',
                              )
                            }
                            className="rounded-lg border border-rose-200 bg-rose-50 px-3 py-1.5 text-xs font-semibold text-rose-700 cursor-pointer"
                          >
                            Record Tech Decline
                          </button>
                        </>
                      )}
                    </div>
                  </div>
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                  <h3 className="font-display text-sm font-bold text-hearth">Eligible Verified Technicians</h3>
                  <input
                    type="text"
                    placeholder="Replacement reason (required if reassigning another technician)"
                    value={replaceReason}
                    onChange={(e) => setReplaceReason(e.target.value)}
                    className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                  />
                  <div className="space-y-2">
                    {(eligibleQuery.data ?? []).map((t) => (
                      <div
                        key={t.id}
                        className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-hairline p-3"
                      >
                        <div>
                          <p className="text-sm font-semibold text-hearth">
                            {t.full_name} ({t.phone_number}) &bull; {t.years_experience}y exp &bull; Rating {t.average_rating}
                          </p>
                          <p className={`text-xs ${t.eligible ? 'text-emerald-700' : 'text-amber-700'}`}>
                            {t.eligible
                              ? `Eligible • ${t.active_job_count} active job(s) • Areas: ${t.service_areas.join(', ') || 'All'}`
                              : `Ineligible: ${t.reasons.join(', ')}`}
                          </p>
                        </div>
                        <button
                          type="button"
                          disabled={!t.eligible || runAction.isPending}
                          onClick={() =>
                            doAction(
                              () =>
                                adminApi.assignTechnician(b.id, {
                                  technician_id: t.id,
                                  replacement_reason: replaceReason.trim(),
                                }),
                              `Assigned ${t.full_name}.`,
                            )
                          }
                          className="inline-flex items-center gap-1 rounded-lg bg-primary disabled:opacity-40 px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                        >
                          <UserPlus className="h-3.5 w-3.5" /> Assign
                        </button>
                      </div>
                    ))}
                  </div>
                </div>

                {(assignmentsQuery.data ?? []).length > 0 && (
                  <div className="rounded-2xl border border-hairline bg-white p-5">
                    <h3 className="font-display text-sm font-bold text-hearth mb-3">Assignment History</h3>
                    <div className="space-y-2 text-xs">
                      {(assignmentsQuery.data ?? []).map((a) => (
                        <div key={a.id} className="rounded-xl bg-surface-soft p-3 flex justify-between">
                          <div>
                            <strong>{a.technician_name}</strong> ({a.technician_phone}) &bull; {a.status}
                            {a.replacement_reason && ` • Replacement: ${a.replacement_reason}`}
                          </div>
                          <span className="text-slate-500">{new Date(a.created_at).toLocaleString()}</span>
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            )}

            {tab === 'comms' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                  <h3 className="font-display text-sm font-bold text-hearth">
                    Record Official WhatsApp / Phone Decision
                  </h3>
                  <div className="grid grid-cols-2 gap-3">
                    <select
                      value={commChannel}
                      onChange={(e) => setCommChannel(e.target.value)}
                      className="rounded-xl border border-hairline px-3 py-2 text-sm"
                    >
                      <option value="WHATSAPP">WhatsApp</option>
                      <option value="PHONE">Phone Call</option>
                      <option value="INTERNAL">Internal Note</option>
                    </select>
                    <select
                      value={commParty}
                      onChange={(e) => setCommParty(e.target.value)}
                      className="rounded-xl border border-hairline px-3 py-2 text-sm"
                    >
                      <option value="CUSTOMER">Customer</option>
                      <option value="TECHNICIAN">Technician</option>
                      <option value="INTERNAL">Internal</option>
                    </select>
                  </div>
                  <input
                    type="text"
                    placeholder="Summary (e.g., Customer confirmed visit for 2 PM)"
                    value={commSummary}
                    onChange={(e) => setCommSummary(e.target.value)}
                    className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                  />
                  <textarea
                    rows={2}
                    placeholder="Detailed notes (optional)"
                    value={commNotes}
                    onChange={(e) => setCommNotes(e.target.value)}
                    className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                  />
                  <button
                    type="button"
                    onClick={() => {
                      if (!commSummary.trim()) return;
                      doAction(async () => {
                        await adminApi.supportLogCommunication(b.id, {
                          channel: commChannel,
                          party: commParty,
                          summary: commSummary.trim(),
                          notes: commNotes.trim(),
                        });
                        setCommSummary('');
                        setCommNotes('');
                      }, 'Logged communication outcome.');
                    }}
                    className="rounded-xl bg-primary px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                  >
                    Save Communication Log
                  </button>
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5">
                  <h3 className="font-display text-sm font-bold text-hearth mb-3">Booking Audit Timeline</h3>
                  <div className="space-y-2 max-h-96 overflow-y-auto">
                    {(historyQuery.data ?? []).map((log) => (
                      <div key={log.id} className="rounded-xl border border-hairline p-3 text-xs">
                        <div className="flex justify-between font-semibold text-hearth">
                          <span>{log.action.replaceAll('_', ' ')}</span>
                          <span className="text-slate-400">{new Date(log.created_at).toLocaleString()}</span>
                        </div>
                        {log.note && <p className="mt-1 text-slate-700">{log.note}</p>}
                        {log.actor_name && <p className="text-slate-400 mt-0.5">By: {log.actor_name}</p>}
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            )}

            {tab === 'estimates' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <form onSubmit={submitEstimate} className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                  <div className="flex items-center justify-between">
                    <h3 className="font-display text-sm font-bold text-hearth">Create Itemised Price Estimate</h3>
                    <button
                      type="button"
                      onClick={() =>
                        setEstItems([...estItems, { name: '', description: '', quantity: 1, unit: 'pcs', unit_price: '0' }])
                      }
                      className="inline-flex items-center gap-1 text-xs font-semibold text-primary cursor-pointer"
                    >
                      <Plus className="h-3.5 w-3.5" /> Add Item
                    </button>
                  </div>
                  {estItems.map((it, idx) => (
                    <div key={idx} className="grid grid-cols-12 gap-2 rounded-xl bg-surface-soft p-2">
                      <input
                        placeholder="Item name"
                        value={it.name}
                        onChange={(e) => {
                          const next = [...estItems];
                          next[idx].name = e.target.value;
                          setEstItems(next);
                        }}
                        className="col-span-5 rounded-lg border border-hairline bg-white px-2 py-1 text-xs"
                      />
                      <input
                        type="number"
                        placeholder="Qty"
                        value={it.quantity}
                        onChange={(e) => {
                          const next = [...estItems];
                          next[idx].quantity = Number(e.target.value) || 1;
                          setEstItems(next);
                        }}
                        className="col-span-2 rounded-lg border border-hairline bg-white px-2 py-1 text-xs"
                      />
                      <input
                        placeholder="Unit"
                        value={it.unit}
                        onChange={(e) => {
                          const next = [...estItems];
                          next[idx].unit = e.target.value;
                          setEstItems(next);
                        }}
                        className="col-span-2 rounded-lg border border-hairline bg-white px-2 py-1 text-xs"
                      />
                      <input
                        type="number"
                        placeholder="Unit NPR"
                        value={it.unit_price}
                        onChange={(e) => {
                          const next = [...estItems];
                          next[idx].unit_price = e.target.value;
                          setEstItems(next);
                        }}
                        className="col-span-3 rounded-lg border border-hairline bg-white px-2 py-1 text-xs"
                      />
                    </div>
                  ))}

                  <div className="grid grid-cols-2 gap-3">
                    <div>
                      <label className="block text-xs font-semibold text-slate-600 mb-1">Labour Charge (NPR)</label>
                      <input
                        type="number"
                        value={estLabour}
                        onChange={(e) => setEstLabour(e.target.value)}
                        className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                      />
                    </div>
                    <div>
                      <label className="block text-xs font-semibold text-slate-600 mb-1">Additional Charges (NPR)</label>
                      <input
                        type="number"
                        value={estAdditional}
                        onChange={(e) => setEstAdditional(e.target.value)}
                        className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                      />
                    </div>
                  </div>
                  <input
                    placeholder="Additional charge description (optional)"
                    value={estAdditionalDesc}
                    onChange={(e) => setEstAdditionalDesc(e.target.value)}
                    className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                  />
                  <input
                    placeholder="Scope / Notes (optional)"
                    value={estMessage}
                    onChange={(e) => setEstMessage(e.target.value)}
                    className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                  />
                  <input
                    placeholder="Terms & conditions (optional)"
                    value={estTerms}
                    onChange={(e) => setEstTerms(e.target.value)}
                    className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                  />
                  <label className="inline-flex items-center gap-2 text-xs font-semibold text-slate-700">
                    <input
                      type="checkbox"
                      checked={estIsChangeOrder}
                      onChange={(e) => setEstIsChangeOrder(e.target.checked)}
                    />
                    Post-confirmation Change Order / Additional Work
                  </label>
                  <div>
                    <button
                      type="submit"
                      disabled={runAction.isPending}
                      className="rounded-xl bg-primary px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                    >
                      Save Price Estimate Draft
                    </button>
                  </div>
                </form>

                <div className="space-y-4">
                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth">Price Estimate Versions</h3>
                    {(quotesQuery.data ?? []).map((q) => (
                      <div key={q.id} className="rounded-xl border border-hairline p-3 space-y-2 text-xs">
                        <div className="flex justify-between items-center">
                          <strong>
                            Estimate v{q.version} {q.is_change_order ? '(Change Order)' : ''} — NPR {q.total_amount}
                          </strong>
                          <StatusBadge status={q.status} />
                        </div>
                        <p className="text-slate-600">
                          Labour {q.labour_cost} + Materials {q.material_cost} + Extra {q.additional_cost}
                        </p>
                        <div className="flex flex-wrap gap-2">
                          {q.status === 'DRAFT' && (
                            <button
                              type="button"
                              onClick={() =>
                                doAction(
                                  () => adminApi.sendPriceEstimate(b.id, q.id),
                                  'Sent Price Estimate to Customer.',
                                )
                              }
                              className="inline-flex items-center gap-1 rounded-lg bg-primary px-3 py-1 text-white font-semibold cursor-pointer"
                            >
                              <Send className="h-3 w-3" /> Send to Customer
                            </button>
                          )}
                          {q.status === 'PENDING' && (
                            <>
                              <button
                                type="button"
                                onClick={() =>
                                  doAction(
                                    () =>
                                      adminApi.recordQuotationApproval(
                                        b.id,
                                        q.id,
                                        'WHATSAPP',
                                        'Approved via WhatsApp',
                                      ),
                                    'Recorded WhatsApp customer approval.',
                                  )
                                }
                                className="rounded-lg bg-emerald-600 px-3 py-1 text-white font-semibold cursor-pointer"
                              >
                                Record WhatsApp Approval
                              </button>
                              <button
                                type="button"
                                onClick={() =>
                                  doAction(
                                    () =>
                                      adminApi.recordQuotationApproval(
                                        b.id,
                                        q.id,
                                        'PHONE',
                                        'Approved via Phone',
                                      ),
                                    'Recorded Phone customer approval.',
                                  )
                                }
                                className="rounded-lg border border-emerald-300 bg-emerald-50 px-3 py-1 text-emerald-800 font-semibold cursor-pointer"
                              >
                                Record Phone Approval
                              </button>
                              <button
                                type="button"
                                onClick={() =>
                                  doAction(
                                    () =>
                                      adminApi.recordQuotationRejection(
                                        b.id,
                                        q.id,
                                        'Customer requested revision',
                                        'WHATSAPP',
                                      ),
                                    'Recorded customer estimate rejection.',
                                  )
                                }
                                className="rounded-lg border border-rose-200 bg-rose-50 px-3 py-1 text-rose-700 font-semibold cursor-pointer"
                              >
                                Record Decline
                              </button>
                            </>
                          )}
                        </div>
                      </div>
                    ))}
                  </div>

                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth flex items-center gap-1.5">
                      <CalendarClock className="h-4 w-4 text-primary" /> Appointment & Inspection Controls
                    </h3>
                    <div className="flex flex-wrap gap-2 items-center">
                      <input
                        type="datetime-local"
                        value={apptLocal}
                        onChange={(e) => setApptLocal(e.target.value)}
                        className="rounded-xl border border-hairline px-3 py-1.5 text-xs"
                      />
                      {b.booking_type === 'INSPECTION_FIRST' && b.status === 'TECHNICIAN_ACCEPTED' && (
                        <button
                          type="button"
                          onClick={() =>
                            doAction(
                              () =>
                                adminApi.scheduleInspection(
                                  b.id,
                                  new Date(apptLocal || Date.now() + 3600 * 1000).toISOString(),
                                ),
                              'Inspection scheduled.',
                            )
                          }
                          className="rounded-xl bg-hearth px-3 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          Schedule Inspection
                        </button>
                      )}
                      {b.status === 'INSPECTION_SCHEDULED' && (
                        <button
                          type="button"
                          onClick={() =>
                            doAction(
                              () => adminApi.completeInspection(b.id, 'Inspection findings reported to Support'),
                              'Marked inspection completed.',
                            )
                          }
                          className="rounded-xl bg-primary px-3 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          Complete Inspection
                        </button>
                      )}
                      {(b.status === 'CONFIRMED' || b.status === 'IN_PROGRESS') && (
                        <button
                          type="button"
                          onClick={() =>
                            doAction(
                              () =>
                                adminApi.confirmAppointment(
                                  b.id,
                                  new Date(apptLocal || Date.now() + 3600 * 1000).toISOString(),
                                  'Confirmed via Support Desk',
                                ),
                              'Confirmed service appointment.',
                            )
                          }
                          className="rounded-xl bg-primary px-3 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          Confirm / Reschedule Appointment
                        </button>
                      )}
                    </div>
                  </div>
                </div>
              </div>
            )}

            {tab === 'work' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-4">
                  <h3 className="font-display text-sm font-bold text-hearth">Before & After Photos + Payment</h3>
                  <div className="flex flex-wrap gap-3">
                    {(b.attachments ?? [])
                      .filter((a) => a.attachment_type !== 'CUSTOMER_PHOTO')
                      .map((att) => (
                        <a key={att.id} href={att.file} target="_blank" rel="noreferrer" className="text-center">
                          <img
                            src={att.file}
                            alt={att.attachment_type}
                            className="h-24 w-24 rounded-xl object-cover border border-hairline"
                          />
                          <span className="block text-[10px] font-semibold text-slate-600 mt-1">
                            {att.attachment_type.replaceAll('_', ' ')}
                          </span>
                        </a>
                      ))}
                  </div>
                  {b.status === 'WORK_SUBMITTED' && (
                    <div className="flex gap-2">
                      <button
                        type="button"
                        onClick={() =>
                          doAction(
                            () => adminApi.confirmWorkCompletion(b.id, 'Customer confirmed via Support'),
                            'Work review confirmed; moved to AWAITING_PAYMENT.',
                          )
                        }
                        className="inline-flex items-center gap-1 rounded-xl bg-primary px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                      >
                        <CheckCircle2 className="h-3.5 w-3.5" /> Record Customer Confirmation
                      </button>
                      <button
                        type="button"
                        onClick={() =>
                          doAction(
                            () => adminApi.rejectWork(b.id, 'Work requires follow-up fix'),
                            'Marked WORK_REJECTED for technician rework.',
                          )
                        }
                        className="rounded-xl border border-rose-200 bg-rose-50 px-3.5 py-2 text-xs font-semibold text-rose-700 cursor-pointer"
                      >
                        Request Rework
                      </button>
                    </div>
                  )}
                  <div className="rounded-xl bg-surface-soft p-3 text-xs space-y-1">
                    <div className="flex items-center justify-between">
                      <strong>Payment Status</strong>
                      <StatusBadge status={b.payment_summary?.status ?? 'PENDING'} />
                    </div>
                    {b.payment_summary && (
                      <>
                        <p>
                          Amount: NPR {b.payment_summary.amount} ({b.payment_summary.payment_method})
                          {b.payment_summary.is_demo && (
                            <span className="ml-2 rounded bg-amber-100 px-1.5 py-0.5 text-[10px] font-bold text-amber-800">
                              DEMO
                            </span>
                          )}
                        </p>
                        <p className="font-mono">Ref: {b.payment_summary.transaction_reference}</p>
                      </>
                    )}
                  </div>
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-4">
                  <h3 className="font-display text-sm font-bold text-hearth">Hold, Complaint & Escalation</h3>
                  <div className="flex gap-2">
                    <input
                      placeholder="Hold reason"
                      value={holdReason}
                      onChange={(e) => setHoldReason(e.target.value)}
                      className="flex-1 rounded-xl border border-hairline px-3 py-2 text-xs"
                    />
                    {b.status === 'ON_HOLD' ? (
                      <button
                        type="button"
                        onClick={() =>
                          doAction(() => adminApi.resumeBooking(b.id), 'Resumed booking from hold.')
                        }
                        className="inline-flex items-center gap-1 rounded-xl bg-primary px-3 py-2 text-xs font-semibold text-white cursor-pointer"
                      >
                        <PlayCircle className="h-3.5 w-3.5" /> Resume
                      </button>
                    ) : (
                      <button
                        type="button"
                        onClick={() =>
                          holdReason.trim() &&
                          doAction(() => adminApi.holdBooking(b.id, holdReason.trim()), 'Booking placed on hold.')
                        }
                        className="inline-flex items-center gap-1 rounded-xl border border-hairline px-3 py-2 text-xs font-semibold text-hearth cursor-pointer"
                      >
                        <PauseCircle className="h-3.5 w-3.5" /> Hold
                      </button>
                    )}
                  </div>

                  <div className="border-t border-hairline pt-3 space-y-2">
                    <p className="text-xs font-semibold text-slate-600">Record Customer Complaint / Feedback</p>
                    <input
                      placeholder="Complaint subject"
                      value={complaintSubject}
                      onChange={(e) => setComplaintSubject(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-xs"
                    />
                    <textarea
                      rows={2}
                      placeholder="Details"
                      value={complaintDesc}
                      onChange={(e) => setComplaintDesc(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-xs"
                    />
                    <div className="flex flex-wrap gap-2">
                      <button
                        type="button"
                        onClick={() =>
                          complaintSubject.trim() &&
                          complaintDesc.trim() &&
                          doAction(async () => {
                            await adminApi.submitComplaintForBooking(
                              b.id,
                              complaintSubject.trim(),
                              complaintDesc.trim(),
                            );
                            setComplaintSubject('');
                            setComplaintDesc('');
                          }, 'Complaint logged for Admin review.')
                        }
                        className="rounded-xl border border-hairline px-3 py-2 text-xs font-semibold text-hearth cursor-pointer"
                      >
                        Record Complaint
                      </button>
                      <button
                        type="button"
                        onClick={() =>
                          doAction(
                            () => adminApi.disputeBooking(b.id, complaintDesc.trim() || 'Escalated by Support'),
                            'Dispute escalated to Admin.',
                          )
                        }
                        className="inline-flex items-center gap-1 rounded-xl bg-rose-600 px-3 py-2 text-xs font-semibold text-white cursor-pointer"
                      >
                        <ShieldAlert className="h-3.5 w-3.5" /> Escalate Dispute to Admin
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            )}
          </>
        )}
      </DataState>
    </div>
  );
}
