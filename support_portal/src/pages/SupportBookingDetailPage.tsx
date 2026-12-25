import { useMemo, useState, type FormEvent } from 'react';
import { Link, useParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  ArrowLeft,
  CalendarClock,
  CheckCircle2,
  CreditCard,
  ExternalLink,
  MapPin,
  MessageCircle,
  PauseCircle,
  Phone,
  PlayCircle,
  Plus,
  QrCode,
  Send,
  ShieldAlert,
  Trash2,
  Upload,
  UserCheck,
  UserPlus,
} from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { useAuth } from '../auth/AuthContext';
import { ConfirmModal, DataState, PageHeader, StatusBadge } from '../components/ui';

type WorkspaceTab = 'details' | 'assignment' | 'estimates' | 'work' | 'comms';

interface ConfirmState {
  title: string;
  message: string;
  confirmLabel: string;
  danger?: boolean;
  onConfirm: () => void;
}

function shortRef(id: string): string {
  return `#${id.slice(0, 8).toUpperCase()}`;
}

function formatWhatsAppUrl(phone: string, prefill: string): string {
  const digits = phone.replace(/[^\d]/g, '');
  const full = digits.startsWith('977') ? digits : `977${digits.replace(/^0+/, '')}`;
  return `https://wa.me/${full}?text=${encodeURIComponent(prefill)}`;
}

export function SupportBookingDetailPage() {
  const { id } = useParams<{ id: string }>();
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const bookingId = id ?? '';

  const [tab, setTab] = useState<WorkspaceTab>('details');
  const [feedback, setFeedback] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);
  const [confirmState, setConfirmState] = useState<ConfirmState | null>(null);

  // Edit details state
  const [editProblem, setEditProblem] = useState('');
  const [editDescription, setEditDescription] = useState('');
  const [editLandmark, setEditLandmark] = useState('');
  const [editNotes, setEditNotes] = useState('');
  const [editInspFee, setEditInspFee] = useState('');
  const [editingInit, setEditingInit] = useState(false);

  // Assign technician state
  const [replaceReason, setReplaceReason] = useState('');
  const [declineReason, setDeclineReason] = useState('');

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

  // Appointment & Hold / Complaint / Rework / Work & Attachment state
  const [apptLocal, setApptLocal] = useState('');
  const [holdReason, setHoldReason] = useState('');
  const [reworkReason, setReworkReason] = useState('');
  const [complaintSubject, setComplaintSubject] = useState('');
  const [complaintDesc, setComplaintDesc] = useState('');
  const [uploadChannel, setUploadChannel] = useState<'WHATSAPP' | 'PHONE' | 'IN_PERSON'>('WHATSAPP');
  const [workNote, setWorkNote] = useState('');
  const [manualPayMethod, setManualPayMethod] = useState<'ESEWA' | 'KHALTI' | 'BANK_TRANSFER' | 'CASH'>('BANK_TRANSFER');
  const [manualPayChannel, setManualPayChannel] = useState<'WHATSAPP' | 'PHONE' | 'IN_PERSON'>('WHATSAPP');
  const [manualPayRef, setManualPayRef] = useState('');
  const [manualPayNote, setManualPayNote] = useState('');
  const [manualPayFile, setManualPayFile] = useState<File | null>(null);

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
  const publicConfigQuery = useQuery({
    queryKey: ['public-config'],
    queryFn: adminApi.getPublicConfig,
    staleTime: 60_000,
  });
  const publicConfig = publicConfigQuery.data;

  const handleAttachmentUpload = (
    file: File | null,
    attachmentType: 'CUSTOMER_PHOTO' | 'BEFORE_PHOTO' | 'AFTER_PHOTO',
    label: string,
  ) => {
    if (!file || !bookingId) return;
    doAction(
      () => adminApi.uploadBookingAttachment(bookingId, file, attachmentType, uploadChannel, `${label} via ${uploadChannel}`),
      `Uploaded ${label} photo (source: ${uploadChannel}).`,
    );
  };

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
    setEditDescription(b.description || '');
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

  const askConfirm = (state: ConfirmState) => setConfirmState(state);

  const estimateTotals = useMemo(() => {
    const itemsSum = estItems.reduce(
      (sum, it) => sum + (it.name.trim() ? (Number(it.quantity) || 1) * (Number(it.unit_price) || 0) : 0),
      0,
    );
    const labour = Number(estLabour) || 0;
    const extra = Number(estAdditional) || 0;
    return {
      itemsSum: itemsSum.toFixed(2),
      labour: labour.toFixed(2),
      extra: extra.toFixed(2),
      grand: (itemsSum + labour + extra).toFixed(2),
    };
  }, [estItems, estLabour, estAdditional]);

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
    if (matTotal + (Number(estLabour) || 0) + (Number(estAdditional) || 0) <= 0) {
      setFeedback({
        kind: 'err',
        text: 'Please add at least one item price or labour/additional charge greater than NPR 0.',
      });
      return;
    }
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
          is_change_order: canCreateChangeOrder && estIsChangeOrder,
          valid_until: validUntil,
        }),
      'Price Estimate saved as DRAFT. Review the version card and send to the customer when ready.',
    );
  };

  const resetEstimateForm = () => {
    setEstItems([{ name: '', description: '', quantity: 1, unit: 'pcs', unit_price: '0' }]);
    setEstLabour('0');
    setEstAdditional('0');
    setEstAdditionalDesc('');
    setEstMessage('');
    setEstTerms('');
    setEstIsChangeOrder(false);
  };

  const isTerminal = b ? ['COMPLETED', 'CANCELLED', 'REJECTED'].includes(b.status) : false;
  const canAssignTech = b
    ? ['REQUESTED', 'TECHNICIAN_ASSIGNED', 'TECHNICIAN_ACCEPTED', 'TECHNICIAN_DECLINED'].includes(b.status)
    : false;
  const canCreateChangeOrder = b
    ? ['CONFIRMED', 'IN_PROGRESS', 'WORK_REJECTED'].includes(b.status)
    : false;
  const canCreateEstimate = b
    ? [
        'TECHNICIAN_ACCEPTED',
        'INSPECTION_COMPLETED',
        'ESTIMATE_RECEIVED',
        'ESTIMATE_REJECTED',
        'QUOTATION_REJECTED',
        'AWAITING_CUSTOMER_APPROVAL',
        'CONFIRMED',
        'IN_PROGRESS',
        'WORK_REJECTED',
      ].includes(b.status)
    : false;

  const commHistoryEntries = useMemo(
    () =>
      (historyQuery.data ?? []).filter(
        (l) => l.action.includes('COMMUNICATION') || l.action.includes('SUPPORT_NOTE') || l.action.includes('APPROVAL'),
      ),
    [historyQuery.data],
  );

  const customerPhotos = (b?.attachments ?? []).filter((a) => a.attachment_type === 'CUSTOMER_PHOTO');
  const beforePhotos = (b?.attachments ?? []).filter((a) => a.attachment_type === 'BEFORE_PHOTO');
  const afterPhotos = (b?.attachments ?? []).filter((a) => a.attachment_type === 'AFTER_PHOTO');

  return (
    <div className="space-y-5">
      <div>
        <Link
          to="/"
          className="inline-flex items-center gap-1.5 text-xs font-semibold text-primary hover:underline"
        >
          <ArrowLeft className="h-3.5 w-3.5" /> Back to Support Dashboard
        </Link>
      </div>

      <DataState
        isLoading={bookingQuery.isLoading}
        isError={bookingQuery.isError}
        error={bookingQuery.error}
        isEmpty={!b}
      >
        {b && (
          <>
            <PageHeader
              title={`${b.service_name} (${shortRef(b.id)})`}
              subtitle={`Channel: ${b.source_channel || 'APP'} • Type: ${
                b.booking_type === 'INSPECTION_FIRST' ? 'Inspection First' : 'Price Estimate Required'
              } • Urgency: ${b.urgency || 'NORMAL'} • Owner: ${b.assigned_support_name || 'Unclaimed'}`}
              action={
                <div className="flex flex-wrap items-center gap-2">
                  <StatusBadge status={b.status} />
                  {b.assigned_support_id !== user?.id ? (
                    <button
                      type="button"
                      disabled={runAction.isPending}
                      onClick={() =>
                        doAction(
                          () => adminApi.supportClaimBooking(b.id, { takeover: true }),
                          'Booking assigned to you.',
                        )
                      }
                      className="inline-flex items-center gap-1.5 rounded-xl bg-hearth hover:bg-primary px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                    >
                      <UserCheck className="h-3.5 w-3.5" />
                      {b.assigned_support_id ? 'Take Over Booking' : 'Claim Booking'}
                    </button>
                  ) : (
                    <button
                      type="button"
                      disabled={runAction.isPending}
                      onClick={() =>
                        doAction(
                          () => adminApi.supportClaimBooking(b.id, { release: true }),
                          'Released booking back to unclaimed queue.',
                        )
                      }
                      className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
                    >
                      Release Ownership
                    </button>
                  )}
                </div>
              }
            />

            {/* Quick Communication Bar (Customer & Technician) */}
            <div className="rounded-2xl border border-hairline bg-white p-4 flex flex-col lg:flex-row lg:items-center justify-between gap-3">
              <div className="flex flex-wrap items-center gap-2.5">
                <span className="text-xs font-bold uppercase tracking-wider text-slate-500 mr-1">
                  Quick Contact:
                </span>
                <a
                  href={formatWhatsAppUrl(
                    b.customer_phone,
                    `Namaste ${b.customer_name}, GHARSEWA Support contacting you regarding Booking ${shortRef(b.id)} (${b.service_name}).`,
                  )}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 px-3 py-1.5 text-xs font-semibold text-white"
                >
                  <MessageCircle className="h-3.5 w-3.5" /> WhatsApp Customer
                </a>
                <a
                  href={`tel:${b.customer_phone}`}
                  className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white hover:bg-surface-soft px-3 py-1.5 text-xs font-semibold text-hearth"
                >
                  <Phone className="h-3.5 w-3.5 text-primary" /> Call Customer
                </a>
                {b.technician_phone && (
                  <>
                    <span className="hidden sm:inline text-slate-300">|</span>
                    <a
                      href={formatWhatsAppUrl(
                        b.technician_phone,
                        `Namaste ${b.technician_name}, GHARSEWA Support regarding assigned Booking ${shortRef(b.id)} (${b.service_name} at ${b.address.street_address}, ${b.address.city}).`,
                      )}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1.5 rounded-xl bg-primary hover:bg-primary-dark px-3 py-1.5 text-xs font-semibold text-white"
                    >
                      <MessageCircle className="h-3.5 w-3.5" /> WhatsApp Technician
                    </a>
                    <a
                      href={`tel:${b.technician_phone}`}
                      className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white hover:bg-surface-soft px-3 py-1.5 text-xs font-semibold text-hearth"
                    >
                      <Phone className="h-3.5 w-3.5 text-primary" /> Call Technician
                    </a>
                  </>
                )}
              </div>
              <p className="text-[11px] text-slate-500">
                Note: Opening WhatsApp or Phone does not auto-log the call — record key decisions in{' '}
                <button
                  type="button"
                  onClick={() => setTab('comms')}
                  className="font-semibold text-primary underline cursor-pointer"
                >
                  Comms & Activity
                </button>
                .
              </p>
            </div>

            {feedback && (
              <div
                className={`flex items-center justify-between rounded-xl border px-4 py-3 text-sm ${
                  feedback.kind === 'ok'
                    ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
                    : 'border-rose-200 bg-rose-50 text-rose-700'
                }`}
              >
                <span>{feedback.text}</span>
                <button
                  type="button"
                  onClick={() => setFeedback(null)}
                  className="text-xs font-semibold underline cursor-pointer"
                >
                  Dismiss
                </button>
              </div>
            )}

            {/* Centralized Workspace Tabs */}
            <div className="flex flex-wrap gap-2 border-b border-hairline pb-3">
              {(
                [
                  ['details', '1. Overview & Location'],
                  ['assignment', '2. Technician & Appointment'],
                  ['estimates', '3. Price Estimates & Approvals'],
                  ['work', '4. Work, Photos & Payment'],
                  ['comms', '5. Comms & Activity Log'],
                ] as Array<[WorkspaceTab, string]>
              ).map(([key, label]) => (
                <button
                  key={key}
                  type="button"
                  onClick={() => setTab(key)}
                  className={`rounded-xl px-4 py-2 text-xs font-semibold transition cursor-pointer ${
                    tab === key
                      ? 'bg-hearth text-white shadow-xs'
                      : 'bg-white border border-hairline text-hearth hover:bg-surface-soft'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>

            {/* TAB 1: Customer Info, Service/Problem Details, Address & Location, Customer Photos */}
            {tab === 'details' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <div className="space-y-5">
                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth">
                      Customer Information & Location
                    </h3>
                    <div className="grid grid-cols-2 gap-2 text-sm">
                      <div>
                        <p className="text-[11px] font-semibold uppercase text-slate-400">Name</p>
                        <p className="font-semibold text-hearth">{b.customer_name}</p>
                      </div>
                      <div>
                        <p className="text-[11px] font-semibold uppercase text-slate-400">Phone</p>
                        <p className="font-semibold text-hearth tabular-nums">{b.customer_phone}</p>
                      </div>
                    </div>
                    <div className="rounded-xl bg-surface-soft/70 p-3 text-xs space-y-1">
                      <p className="font-semibold text-hearth flex items-center gap-1.5">
                        <MapPin className="h-3.5 w-3.5 text-primary" />
                        {b.address.street_address}, {b.address.city}
                        {b.address.ward_number ? `-${b.address.ward_number}` : ''}, {b.address.district}
                      </p>
                      {b.location_landmark && <p className="text-slate-600">Landmark: {b.location_landmark}</p>}
                      {b.service_latitude && b.service_longitude && (
                        <a
                          href={`https://maps.google.com/?q=${b.service_latitude},${b.service_longitude}`}
                          target="_blank"
                          rel="noreferrer"
                          className="inline-flex items-center gap-1 font-semibold text-primary hover:underline pt-1"
                        >
                          Open Pinned Map Location ({b.service_latitude}, {b.service_longitude}){' '}
                          <ExternalLink className="h-3 w-3" />
                        </a>
                      )}
                    </div>
                  </div>

                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth">
                      Service, Schedule & Customer Photos
                    </h3>
                    <div className="text-xs text-slate-700 space-y-1.5">
                      <p>
                        <strong>Service:</strong> {b.service_name} ({b.booking_type})
                      </p>
                      <p>
                        <strong>Problem:</strong> {b.problem_name || 'Not specified'}
                      </p>
                      <p>
                        <strong>Description:</strong> {b.description || 'None'}
                      </p>
                      <p>
                        <strong>Preferred Time:</strong>{' '}
                        {b.preferred_datetime ? new Date(b.preferred_datetime).toLocaleString() : 'Flexible'}
                      </p>
                      {b.customer_notes && (
                        <p>
                          <strong>Important Notes:</strong> {b.customer_notes}
                        </p>
                      )}
                    </div>

                    <div className="pt-2 border-t border-hairline space-y-2">
                      <div className="flex flex-wrap items-center justify-between gap-2">
                        <p className="text-xs font-semibold text-slate-600">
                          Customer Problem Photos ({customerPhotos.length})
                        </p>
                        {!isTerminal && (
                          <div className="flex items-center gap-2">
                            <select
                              aria-label="Photo source channel"
                              value={uploadChannel}
                              onChange={(e) =>
                                setUploadChannel(e.target.value as 'WHATSAPP' | 'PHONE' | 'IN_PERSON')
                              }
                              className="rounded-lg border border-hairline px-2 py-1 text-[11px]"
                            >
                              <option value="WHATSAPP">WhatsApp</option>
                              <option value="PHONE">Phone</option>
                              <option value="IN_PERSON">In Person</option>
                            </select>
                            <label className="inline-flex items-center gap-1 rounded-lg bg-primary-soft px-2.5 py-1 text-[11px] font-semibold text-primary hover:bg-primary/15 cursor-pointer">
                              <Upload className="h-3 w-3" /> Upload Photo
                              <input
                                type="file"
                                accept="image/*"
                                className="hidden"
                                disabled={runAction.isPending}
                                onChange={(e) => {
                                  handleAttachmentUpload(
                                    e.target.files?.[0] ?? null,
                                    'CUSTOMER_PHOTO',
                                    'Customer problem photo',
                                  );
                                  e.target.value = '';
                                }}
                              />
                            </label>
                          </div>
                        )}
                      </div>
                      {customerPhotos.length === 0 ? (
                        <p className="text-xs text-slate-400">
                          No customer photos attached yet. Upload images received on WhatsApp here.
                        </p>
                      ) : (
                        <div className="flex flex-wrap gap-2.5">
                          {customerPhotos.map((att) => (
                            <a
                              key={att.id}
                              href={att.file}
                              target="_blank"
                              rel="noreferrer"
                              className="group block w-24 space-y-1"
                            >
                              <img
                                src={att.file}
                                alt="Customer problem"
                                className="h-20 w-24 rounded-xl object-cover border border-hairline group-hover:opacity-90"
                              />
                              <p className="text-[10px] leading-tight text-slate-500 truncate">
                                {att.source_channel || 'APP'}
                                {att.provided_by_name ? ` • ${att.provided_by_name}` : ''}
                              </p>
                            </a>
                          ))}
                        </div>
                      )}
                    </div>
                  </div>
                </div>

                {/* Clarified Details Editor */}
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3 h-fit">
                  <h3 className="font-display text-sm font-bold text-hearth">
                    Update Clarified Request Details
                  </h3>
                  <p className="text-xs text-slate-500">
                    Use this form to fill in missing details confirmed during your call or WhatsApp chat.
                  </p>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Problem Summary</label>
                    <input
                      type="text"
                      disabled={isTerminal}
                      value={editProblem}
                      onChange={(e) => setEditProblem(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm disabled:bg-surface-soft"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Detailed Description</label>
                    <textarea
                      rows={2}
                      disabled={isTerminal}
                      value={editDescription}
                      onChange={(e) => setEditDescription(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm disabled:bg-surface-soft"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Landmark / Directions</label>
                    <input
                      type="text"
                      disabled={isTerminal}
                      value={editLandmark}
                      onChange={(e) => setEditLandmark(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm disabled:bg-surface-soft"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">
                      Important Coordination Notes
                    </label>
                    <textarea
                      rows={2}
                      disabled={isTerminal}
                      value={editNotes}
                      onChange={(e) => setEditNotes(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm disabled:bg-surface-soft"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">Inspection Fee (NPR)</label>
                    <input
                      type="number"
                      disabled={isTerminal}
                      value={editInspFee}
                      onChange={(e) => setEditInspFee(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm disabled:bg-surface-soft"
                    />
                  </div>
                  {!isTerminal && (
                    <div className="flex justify-end gap-2 pt-2">
                      <button
                        type="button"
                        onClick={() => {
                          setEditProblem(b.problem_name || '');
                          setEditDescription(b.description || '');
                          setEditLandmark(b.location_landmark || '');
                          setEditNotes(b.customer_notes || '');
                          setEditInspFee(b.inspection_fee || '0.00');
                        }}
                        className="rounded-xl border border-hairline px-3.5 py-2 text-xs font-semibold text-hearth cursor-pointer"
                      >
                        Reset
                      </button>
                      <button
                        type="button"
                        disabled={runAction.isPending}
                        onClick={() =>
                          doAction(
                            () =>
                              adminApi.supportUpdateBooking(b.id, {
                                problem_name: editProblem,
                                description: editDescription,
                                location_landmark: editLandmark,
                                customer_notes: editNotes,
                                inspection_fee: editInspFee || '0.00',
                              }),
                            'Saved clarified booking details.',
                          )
                        }
                        className="rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                      >
                        Save Details
                      </button>
                    </div>
                  )}
                </div>
              </div>
            )}

            {/* TAB 2: Technician Assignment, Tech Response, Inspection & Appointment Scheduling */}
            {tab === 'assignment' && (
              <div className="space-y-5">
                <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth">Assigned Technician</h3>
                    <p className="text-sm text-slate-700">
                      {b.technician_name ? (
                        <>
                          <strong>{b.technician_name}</strong> ({b.technician_phone})
                        </>
                      ) : (
                        'No technician assigned yet.'
                      )}
                    </p>
                    {b.status === 'TECHNICIAN_ASSIGNED' && (
                      <div className="pt-2 space-y-2 border-t border-hairline">
                        <p className="text-xs font-semibold text-slate-600">
                          Record Technician Phone / WhatsApp Response
                        </p>
                        <div className="flex flex-wrap gap-2">
                          <button
                            type="button"
                            disabled={runAction.isPending}
                            onClick={() =>
                              doAction(
                                () => adminApi.recordTechAccept(b.id, 'Confirmed by phone/WhatsApp'),
                                'Recorded technician acceptance.',
                              )
                            }
                            className="rounded-xl bg-primary px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                          >
                            Record Tech Accept
                          </button>
                          <input
                            type="text"
                            placeholder="Decline reason (optional)"
                            value={declineReason}
                            onChange={(e) => setDeclineReason(e.target.value)}
                            className="flex-1 min-w-36 rounded-xl border border-hairline px-3 py-1.5 text-xs"
                          />
                          <button
                            type="button"
                            disabled={runAction.isPending}
                            onClick={() =>
                              doAction(
                                () =>
                                  adminApi.recordTechDecline(
                                    b.id,
                                    declineReason.trim() || 'Technician unavailable',
                                  ),
                                'Recorded technician decline; select another technician below.',
                              )
                            }
                            className="rounded-xl border border-rose-200 bg-rose-50 px-3 py-2 text-xs font-semibold text-rose-700 cursor-pointer"
                          >
                            Record Decline
                          </button>
                        </div>
                      </div>
                    )}
                  </div>

                  {/* Appointment & Inspection Details */}
                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth flex items-center gap-1.5">
                      <CalendarClock className="h-4 w-4 text-primary" /> Appointment & Inspection Schedule
                    </h3>
                    <div className="text-xs text-slate-600 space-y-1">
                      <p>
                        <strong>Customer Preferred:</strong>{' '}
                        {b.preferred_datetime ? new Date(b.preferred_datetime).toLocaleString() : 'Not specified'}
                      </p>
                      <p>
                        <strong>Inspection Scheduled:</strong>{' '}
                        {b.inspection_scheduled_at
                          ? new Date(b.inspection_scheduled_at).toLocaleString()
                          : 'Not scheduled'}
                      </p>
                      <p>
                        <strong>Confirmed Appointment:</strong>{' '}
                        {b.scheduled_appointment_at
                          ? new Date(b.scheduled_appointment_at).toLocaleString()
                          : 'Pending'}
                      </p>
                    </div>
                    {!isTerminal && (
                      <div className="flex flex-wrap gap-2 items-center pt-1">
                        <input
                          type="datetime-local"
                          aria-label="Appointment or Inspection Date Time"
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
                    )}
                  </div>
                </div>

                {canAssignTech && (
                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    {(() => {
                      const allTechs = eligibleQuery.data ?? [];
                      const eligibleCount = allTechs.filter((t) => t.eligible).length;
                      return (
                        <div className="flex flex-wrap items-baseline justify-between gap-2">
                          <h3 className="font-display text-sm font-bold text-hearth">
                            Verified Technicians ({eligibleCount} eligible of {allTechs.length})
                          </h3>
                          <span className="text-[11px] text-slate-500">
                            Booking requires: <strong>{b.service_name}</strong> • {b.address.city}
                            {b.address.ward_number ? ` (Ward ${b.address.ward_number})` : ''}
                          </span>
                        </div>
                      );
                    })()}
                    {b.technician_id && (
                      <input
                        type="text"
                        placeholder="Reason for replacing current technician (required when replacing)"
                        value={replaceReason}
                        onChange={(e) => setReplaceReason(e.target.value)}
                        className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                      />
                    )}
                    {eligibleQuery.isLoading ? (
                      <p className="text-xs text-slate-500 py-2">Loading verified technicians...</p>
                    ) : eligibleQuery.isError ? (
                      <p className="text-xs text-rose-700 bg-rose-50 border border-rose-200 rounded-xl px-3 py-2">
                        {extractErrorMessage(eligibleQuery.error)}
                      </p>
                    ) : (eligibleQuery.data ?? []).length === 0 ? (
                      <p className="text-xs text-amber-800 bg-amber-50 border border-amber-200 rounded-xl px-3 py-2">
                        No verified, active technicians found yet. Ask Admin to verify the technician account first.
                      </p>
                    ) : (
                    <div className="space-y-2">
                      {(eligibleQuery.data ?? []).map((t) => (
                        <div
                          key={t.id}
                          className={`flex flex-wrap items-center justify-between gap-3 rounded-xl border p-3 ${
                            t.eligible ? 'border-hairline bg-white' : 'border-amber-200 bg-amber-50/40'
                          }`}
                        >
                          <div className="space-y-0.5 min-w-0 flex-1">
                            <p className="text-sm font-semibold text-hearth">
                              {t.full_name} ({t.phone_number}) &bull; {t.years_experience}y exp &bull; Rating{' '}
                              {t.average_rating}
                            </p>
                            {t.services && (
                              <p className="text-xs text-slate-600">
                                Services: {t.services.length > 0 ? t.services.join(', ') : 'None added yet'}
                              </p>
                            )}
                            <p className={`text-xs ${t.eligible ? 'text-emerald-700' : 'text-amber-800'}`}>
                              {t.eligible
                                ? `Eligible • ${t.active_job_count} active job(s) • Areas: ${
                                    t.service_areas.join(', ') || 'All'
                                  }`
                                : `Ineligible: ${t.reasons.join(' • ')}`}
                            </p>
                          </div>
                          <button
                            type="button"
                            disabled={!t.eligible || runAction.isPending}
                            onClick={() => {
                              if (b.technician_id && !replaceReason.trim()) {
                                setFeedback({
                                  kind: 'err',
                                  text: 'Please provide a replacement reason before assigning a new technician.',
                                });
                                return;
                              }
                              const doAssign = () =>
                                doAction(
                                  () =>
                                    adminApi.assignTechnician(b.id, {
                                      technician_id: t.id,
                                      replacement_reason: replaceReason.trim(),
                                    }),
                                  `Assigned ${t.full_name}.`,
                                );
                              if (b.technician_id) {
                                askConfirm({
                                  title: 'Replace Assigned Technician?',
                                  message: `This will revoke access for ${b.technician_name} and assign ${t.full_name}.`,
                                  confirmLabel: 'Replace Technician',
                                  onConfirm: () => {
                                    setConfirmState(null);
                                    doAssign();
                                  },
                                });
                              } else {
                                doAssign();
                              }
                            }}
                            className="inline-flex items-center gap-1 rounded-xl bg-primary disabled:opacity-40 px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                          >
                            <UserPlus className="h-3.5 w-3.5" /> {b.technician_id ? 'Replace' : 'Assign'}
                          </button>
                        </div>
                      ))}
                    </div>
                    )}
                  </div>
                )}

                {(assignmentsQuery.data ?? []).length > 0 && (
                  <div className="rounded-2xl border border-hairline bg-white p-5">
                    <h3 className="font-display text-sm font-bold text-hearth mb-3">Assignment History</h3>
                    <div className="space-y-2 text-xs">
                      {(assignmentsQuery.data ?? []).map((a) => (
                        <div key={a.id} className="rounded-xl bg-surface-soft p-3 flex flex-wrap justify-between gap-2">
                          <div>
                            <strong>{a.technician_name}</strong> ({a.technician_phone}) &bull;{' '}
                            <StatusBadge status={a.status} />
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

            {/* TAB 3: Itemised Price Estimates & Customer Approvals */}
            {tab === 'estimates' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                {canCreateEstimate ? (
                  <form onSubmit={submitEstimate} className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <div className="flex items-center justify-between">
                      <h3 className="font-display text-sm font-bold text-hearth">Create Itemised Price Estimate</h3>
                      <button
                        type="button"
                        onClick={() =>
                          setEstItems([
                            ...estItems,
                            { name: '', description: '', quantity: 1, unit: 'pcs', unit_price: '0' },
                          ])
                        }
                        className="inline-flex items-center gap-1 text-xs font-semibold text-primary cursor-pointer"
                      >
                        <Plus className="h-3.5 w-3.5" /> Add Item
                      </button>
                    </div>

                    <div className="space-y-2">
                      {estItems.map((it, idx) => {
                        const rowTotal = ((Number(it.quantity) || 1) * (Number(it.unit_price) || 0)).toFixed(2);
                        return (
                          <div key={idx} className="rounded-xl bg-surface-soft p-2.5 space-y-2">
                            <div className="grid grid-cols-12 gap-2 items-center">
                              <input
                                placeholder="Item / Material Name"
                                value={it.name}
                                onChange={(e) => {
                                  const next = [...estItems];
                                  next[idx].name = e.target.value;
                                  setEstItems(next);
                                }}
                                className="col-span-5 rounded-lg border border-hairline bg-white px-2.5 py-1.5 text-xs"
                              />
                              <input
                                type="number"
                                min={1}
                                placeholder="Qty"
                                value={it.quantity}
                                onChange={(e) => {
                                  const next = [...estItems];
                                  next[idx].quantity = Number(e.target.value) || 1;
                                  setEstItems(next);
                                }}
                                className="col-span-2 rounded-lg border border-hairline bg-white px-2 py-1.5 text-xs"
                              />
                              <input
                                placeholder="Unit"
                                value={it.unit}
                                onChange={(e) => {
                                  const next = [...estItems];
                                  next[idx].unit = e.target.value;
                                  setEstItems(next);
                                }}
                                className="col-span-2 rounded-lg border border-hairline bg-white px-2 py-1.5 text-xs"
                              />
                              <input
                                type="number"
                                min={0}
                                placeholder="Rate"
                                value={it.unit_price}
                                onChange={(e) => {
                                  const next = [...estItems];
                                  next[idx].unit_price = e.target.value;
                                  setEstItems(next);
                                }}
                                className="col-span-2 rounded-lg border border-hairline bg-white px-2 py-1.5 text-xs"
                              />
                              <button
                                type="button"
                                aria-label="Remove item"
                                onClick={() =>
                                  estItems.length > 1 && setEstItems(estItems.filter((_, i) => i !== idx))
                                }
                                className="col-span-1 flex justify-center text-slate-400 hover:text-rose-600 cursor-pointer"
                              >
                                <Trash2 className="h-3.5 w-3.5" />
                              </button>
                            </div>
                            <div className="flex items-center justify-between gap-2">
                              <input
                                placeholder="Item description (optional)"
                                value={it.description}
                                onChange={(e) => {
                                  const next = [...estItems];
                                  next[idx].description = e.target.value;
                                  setEstItems(next);
                                }}
                                className="flex-1 rounded-lg border border-hairline bg-white px-2.5 py-1 text-[11px]"
                              />
                              <span className="text-[11px] font-bold text-hearth tabular-nums">
                                Item Total: NPR {rowTotal}
                              </span>
                            </div>
                          </div>
                        );
                      })}
                    </div>

                    <div className="grid grid-cols-2 gap-3">
                      <div>
                        <label className="block text-xs font-semibold text-slate-600 mb-1">
                          Labour Charge (NPR)
                        </label>
                        <input
                          type="number"
                          min={0}
                          value={estLabour}
                          onChange={(e) => setEstLabour(e.target.value)}
                          className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                        />
                      </div>
                      <div>
                        <label className="block text-xs font-semibold text-slate-600 mb-1">
                          Additional Charges (NPR)
                        </label>
                        <input
                          type="number"
                          min={0}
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
                      placeholder="Message / scope explanation for customer (optional)"
                      value={estMessage}
                      onChange={(e) => setEstMessage(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                    <input
                      placeholder="Terms & warranty note (optional)"
                      value={estTerms}
                      onChange={(e) => setEstTerms(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                    {canCreateChangeOrder && (
                      <label className="inline-flex items-center gap-2 text-xs font-semibold text-slate-700">
                        <input
                          type="checkbox"
                          checked={estIsChangeOrder}
                          onChange={(e) => setEstIsChangeOrder(e.target.checked)}
                        />
                        Post-confirmation Change Order / Additional Work
                      </label>
                    )}

                    {/* Live Calculation Review */}
                    <div className="rounded-xl bg-primary-soft/60 border border-primary/20 p-3 text-xs space-y-1">
                      <div className="flex justify-between">
                        <span>Materials Total</span>
                        <span className="tabular-nums font-semibold">NPR {estimateTotals.itemsSum}</span>
                      </div>
                      <div className="flex justify-between">
                        <span>Labour Charge</span>
                        <span className="tabular-nums font-semibold">NPR {estimateTotals.labour}</span>
                      </div>
                      <div className="flex justify-between">
                        <span>Additional Charges</span>
                        <span className="tabular-nums font-semibold">NPR {estimateTotals.extra}</span>
                      </div>
                      <div className="flex justify-between border-t border-primary/20 pt-1 text-sm font-bold text-hearth">
                        <span>Estimated Total</span>
                        <span className="tabular-nums">NPR {estimateTotals.grand}</span>
                      </div>
                    </div>

                    <div className="flex justify-end gap-2">
                      <button
                        type="button"
                        onClick={resetEstimateForm}
                        className="rounded-xl border border-hairline px-3.5 py-2 text-xs font-semibold text-hearth cursor-pointer"
                      >
                        Clear
                      </button>
                      <button
                        type="submit"
                        disabled={runAction.isPending}
                        className="rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                      >
                        Save Price Estimate Draft
                      </button>
                    </div>
                  </form>
                ) : (
                  <div className="rounded-2xl border border-hairline bg-white p-5 text-sm text-slate-600">
                    Price Estimates can be created after a technician accepts the job (current status:{' '}
                    <strong>{b.status}</strong>).
                  </div>
                )}

                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3 h-fit">
                  <h3 className="font-display text-sm font-bold text-hearth">
                    Price Estimates & Customer Approval History
                  </h3>
                  {(quotesQuery.data ?? []).length === 0 ? (
                    <p className="text-xs text-slate-500">No Price Estimates created for this booking yet.</p>
                  ) : (
                    (quotesQuery.data ?? []).map((q) => (
                      <div key={q.id} className="rounded-xl border border-hairline p-3.5 space-y-2 text-xs">
                        <div className="flex justify-between items-center gap-2">
                          <strong className="text-sm text-hearth">
                            Estimate v{q.version} {q.is_change_order ? '(Change Order)' : ''} — NPR {q.total_amount}
                          </strong>
                          <StatusBadge status={q.status} />
                        </div>
                        <p className="text-slate-600">
                          Materials {q.material_cost} + Labour {q.labour_cost} + Extra {q.additional_cost}
                        </p>
                        {q.description && <p className="text-slate-700">{q.description}</p>}
                        {q.customer_response_at && (
                          <p className="text-[11px] font-medium text-emerald-700">
                            Customer Response: {new Date(q.customer_response_at).toLocaleString()}
                            {q.approval_channel ? ` via ${q.approval_channel}` : ''}
                          </p>
                        )}
                        <div className="flex flex-wrap gap-2 pt-1">
                          {q.status === 'DRAFT' && (
                            <button
                              type="button"
                              onClick={() =>
                                askConfirm({
                                  title: `Send Price Estimate v${q.version} to Customer?`,
                                  message: `This will notify ${b.customer_name} of the NPR ${q.total_amount} Price Estimate for approval.`,
                                  confirmLabel: 'Confirm & Send',
                                  onConfirm: () => {
                                    setConfirmState(null);
                                    doAction(
                                      () => adminApi.sendPriceEstimate(b.id, q.id),
                                      'Sent Price Estimate to Customer.',
                                    );
                                  },
                                })
                              }
                              className="inline-flex items-center gap-1 rounded-xl bg-primary px-3 py-1.5 text-white font-semibold cursor-pointer"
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
                                className="rounded-xl bg-emerald-600 px-3 py-1.5 text-white font-semibold cursor-pointer"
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
                                className="rounded-xl border border-emerald-300 bg-emerald-50 px-3 py-1.5 text-emerald-800 font-semibold cursor-pointer"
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
                                        'Customer declined estimate',
                                        'WHATSAPP',
                                      ),
                                    'Recorded customer estimate decline.',
                                  )
                                }
                                className="rounded-xl border border-rose-200 bg-rose-50 px-3 py-1.5 text-rose-700 font-semibold cursor-pointer"
                              >
                                Record Decline
                              </button>
                            </>
                          )}
                        </div>
                      </div>
                    ))
                  )}
                </div>
              </div>
            )}

            {/* TAB 4: Work Photos, Payment Info, Hold, Complaint & Dispute Escalation */}
            {tab === 'work' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-4">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <h3 className="font-display text-sm font-bold text-hearth">Work Progress & Before/After Photos</h3>
                    {!isTerminal && (
                      <select
                        aria-label="Evidence source channel"
                        value={uploadChannel}
                        onChange={(e) =>
                          setUploadChannel(e.target.value as 'WHATSAPP' | 'PHONE' | 'IN_PERSON')
                        }
                        className="rounded-lg border border-hairline px-2 py-1 text-[11px]"
                      >
                        <option value="WHATSAPP">Source: WhatsApp</option>
                        <option value="PHONE">Source: Phone</option>
                        <option value="IN_PERSON">Source: In Person</option>
                      </select>
                    )}
                  </div>

                  {/* Support-Operated Work Progress Transitions */}
                  {['CONFIRMED', 'IN_PROGRESS', 'WORK_REJECTED'].includes(b.status) && (
                    <div className="rounded-xl bg-primary-soft/50 border border-primary/20 p-3 space-y-2">
                      <p className="text-xs font-semibold text-hearth">
                        Record Technician Work Progress (Reported via WhatsApp / Phone)
                      </p>
                      <input
                        type="text"
                        placeholder="Optional note from technician (e.g. Started leak repair)"
                        value={workNote}
                        onChange={(e) => setWorkNote(e.target.value)}
                        className="w-full rounded-xl border border-hairline bg-white px-3 py-1.5 text-xs"
                      />
                      <div className="flex flex-wrap gap-2">
                        {(b.status === 'CONFIRMED' || b.status === 'WORK_REJECTED') && (
                          <button
                            type="button"
                            disabled={runAction.isPending}
                            onClick={() =>
                              doAction(async () => {
                                await adminApi.startWork(
                                  b.id,
                                  workNote.trim() || 'Technician started work (reported to Support)',
                                  uploadChannel,
                                );
                                setWorkNote('');
                              }, 'Marked booking IN_PROGRESS.')
                            }
                            className="inline-flex items-center gap-1 rounded-xl bg-hearth hover:bg-primary px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                          >
                            <PlayCircle className="h-3.5 w-3.5" /> Record Start Work
                          </button>
                        )}
                        {(b.status === 'IN_PROGRESS' || b.status === 'WORK_REJECTED') && (
                          <button
                            type="button"
                            disabled={runAction.isPending}
                            onClick={() =>
                              doAction(async () => {
                                await adminApi.completeWork(
                                  b.id,
                                  workNote.trim() || 'Technician completed work (reported to Support)',
                                  uploadChannel,
                                );
                                setWorkNote('');
                              }, 'Work submitted for review.')
                            }
                            className="inline-flex items-center gap-1 rounded-xl bg-primary hover:bg-primary-dark px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                          >
                            <CheckCircle2 className="h-3.5 w-3.5" /> Record Work Completed & Submit
                          </button>
                        )}
                      </div>
                      {(b.status === 'IN_PROGRESS' || b.status === 'WORK_REJECTED') && afterPhotos.length === 0 && (
                        <p className="text-[11px] text-slate-500">
                          <strong>After Work</strong> photo is optional — you can upload one below or record work as completed directly.
                        </p>
                      )}
                    </div>
                  )}

                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <div className="rounded-xl border border-hairline p-3 space-y-2">
                      <div className="flex items-center justify-between gap-2">
                        <p className="text-xs font-bold text-hearth">Before Work ({beforePhotos.length})</p>
                        {!isTerminal && (
                          <label className="inline-flex items-center gap-1 rounded-lg bg-primary-soft px-2 py-1 text-[11px] font-semibold text-primary hover:bg-primary/15 cursor-pointer">
                            <Upload className="h-3 w-3" /> Add
                            <input
                              type="file"
                              accept="image/*"
                              className="hidden"
                              disabled={runAction.isPending}
                              onChange={(e) => {
                                handleAttachmentUpload(
                                  e.target.files?.[0] ?? null,
                                  'BEFORE_PHOTO',
                                  'Before work photo',
                                );
                                e.target.value = '';
                              }}
                            />
                          </label>
                        )}
                      </div>
                      {beforePhotos.length === 0 ? (
                        <p className="text-xs text-slate-400">No Before photos uploaded yet.</p>
                      ) : (
                        <div className="flex flex-wrap gap-2">
                          {beforePhotos.map((att) => (
                            <a key={att.id} href={att.file} target="_blank" rel="noreferrer" className="block w-20 space-y-0.5">
                              <img
                                src={att.file}
                                alt="Before work"
                                className="h-20 w-20 rounded-xl object-cover border border-hairline"
                              />
                              <p className="text-[10px] text-slate-500 truncate">{att.source_channel || 'APP'}</p>
                            </a>
                          ))}
                        </div>
                      )}
                    </div>

                    <div className="rounded-xl border border-hairline p-3 space-y-2">
                      <div className="flex items-center justify-between gap-2">
                        <p className="text-xs font-bold text-hearth">After Work ({afterPhotos.length})</p>
                        {!isTerminal && (
                          <label className="inline-flex items-center gap-1 rounded-lg bg-primary-soft px-2 py-1 text-[11px] font-semibold text-primary hover:bg-primary/15 cursor-pointer">
                            <Upload className="h-3 w-3" /> Add
                            <input
                              type="file"
                              accept="image/*"
                              className="hidden"
                              disabled={runAction.isPending}
                              onChange={(e) => {
                                handleAttachmentUpload(
                                  e.target.files?.[0] ?? null,
                                  'AFTER_PHOTO',
                                  'After work photo',
                                );
                                e.target.value = '';
                              }}
                            />
                          </label>
                        )}
                      </div>
                      {afterPhotos.length === 0 ? (
                        <p className="text-xs text-slate-400">No After photos uploaded yet.</p>
                      ) : (
                        <div className="flex flex-wrap gap-2">
                          {afterPhotos.map((att) => (
                            <a key={att.id} href={att.file} target="_blank" rel="noreferrer" className="block w-20 space-y-0.5">
                              <img
                                src={att.file}
                                alt="After work"
                                className="h-20 w-20 rounded-xl object-cover border border-hairline"
                              />
                              <p className="text-[10px] text-slate-500 truncate">{att.source_channel || 'APP'}</p>
                            </a>
                          ))}
                        </div>
                      )}
                    </div>
                  </div>

                  {b.status === 'WORK_SUBMITTED' && (
                    <div className="rounded-xl bg-amber-50/70 border border-amber-200 p-3 space-y-2">
                      <p className="text-xs font-semibold text-amber-900">Review Submitted Work</p>
                      <div className="flex flex-wrap gap-2">
                        <button
                          type="button"
                          onClick={() =>
                            doAction(
                              () => adminApi.confirmWorkCompletion(b.id, 'Customer confirmed via Support'),
                              'Work review confirmed; customer can now complete payment.',
                            )
                          }
                          className="inline-flex items-center gap-1 rounded-xl bg-primary px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" /> Record Customer Work Confirmation
                        </button>
                      </div>
                      <div className="flex gap-2 pt-1">
                        <input
                          placeholder="Reason if work requires rework"
                          value={reworkReason}
                          onChange={(e) => setReworkReason(e.target.value)}
                          className="flex-1 rounded-xl border border-hairline bg-white px-3 py-1.5 text-xs"
                        />
                        <button
                          type="button"
                          onClick={() =>
                            askConfirm({
                              title: 'Send Back for Rework?',
                              message: 'This returns the job to the technician for corrections.',
                              confirmLabel: 'Request Rework',
                              danger: true,
                              onConfirm: () => {
                                setConfirmState(null);
                                doAction(
                                  () =>
                                    adminApi.rejectWork(
                                      b.id,
                                      reworkReason.trim() || 'Work requires follow-up fix',
                                    ),
                                  'Returned booking to technician for rework.',
                                );
                              },
                            })
                          }
                          className="rounded-xl border border-rose-200 bg-rose-50 px-3 py-1.5 text-xs font-semibold text-rose-700 cursor-pointer"
                        >
                          Request Rework
                        </button>
                      </div>
                    </div>
                  )}

                  {/* Section 11: Payment Information, QR Sharing & Demo Recording */}
                  <div className="rounded-xl bg-surface-soft p-3.5 text-xs space-y-2.5">
                    <div className="flex items-center justify-between">
                      <span className="font-bold text-hearth flex items-center gap-1.5">
                        <CreditCard className="h-3.5 w-3.5 text-primary" /> Payment Information
                      </span>
                      <StatusBadge status={b.payment_summary?.status ?? 'PENDING'} />
                    </div>
                    {b.final_price && (
                      <p className="font-semibold text-hearth">Approved Booking Amount: NPR {b.final_price}</p>
                    )}
                    {b.payment_summary ? (
                      <>
                        <p>
                          Paid: NPR {b.payment_summary.amount} ({b.payment_summary.payment_method})
                          {b.payment_summary.is_demo && (
                            <span className="ml-2 rounded bg-amber-100 px-1.5 py-0.5 text-[10px] font-bold text-amber-800">
                              DEMO
                            </span>
                          )}
                        </p>
                        {b.payment_summary.transaction_reference && (
                          <p className="font-mono">Ref: {b.payment_summary.transaction_reference}</p>
                        )}
                        {b.payment_summary.receipt_url && (
                          <div className="pt-1">
                            <a
                              href={b.payment_summary.receipt_url}
                              target="_blank"
                              rel="noreferrer"
                              className="inline-flex items-center gap-2 rounded-lg border border-hairline bg-white p-1.5 hover:border-primary"
                            >
                              <img
                                src={b.payment_summary.receipt_url}
                                alt="Payment receipt"
                                className="h-12 w-12 rounded object-cover"
                              />
                              <span className="text-[11px] font-semibold text-primary pr-1 inline-flex items-center gap-1">
                                View Payment Receipt <ExternalLink className="h-3 w-3" />
                              </span>
                            </a>
                          </div>
                        )}
                      </>
                    ) : (
                      <p className="text-slate-500">Customer has not completed payment yet.</p>
                    )}

                    {/* Payment QR & Instructions Sharing */}
                    {(publicConfig?.payment_instructions || publicConfig?.payment_qr_url) && (
                      <div className="rounded-xl border border-hairline bg-white p-3 space-y-2">
                        <p className="font-bold text-hearth flex items-center gap-1.5">
                          <QrCode className="h-3.5 w-3.5 text-primary" /> GHARSEWA Payment Instructions & QR
                        </p>
                        <div className="flex flex-col sm:flex-row gap-3 items-start">
                          {publicConfig.payment_qr_url && (
                            <a href={publicConfig.payment_qr_url} target="_blank" rel="noreferrer" className="shrink-0">
                              <img
                                src={publicConfig.payment_qr_url}
                                alt="GHARSEWA payment QR"
                                className="h-24 w-24 rounded-lg border border-hairline object-contain bg-white"
                              />
                            </a>
                          )}
                          <div className="space-y-1.5 text-[11px] text-slate-600">
                            {publicConfig.payment_instructions && (
                              <p className="whitespace-pre-line">{publicConfig.payment_instructions}</p>
                            )}
                            <a
                              href={formatWhatsAppUrl(
                                b.customer_phone,
                                `Namaste ${b.customer_name}, please find payment instructions for GHARSEWA Booking ${shortRef(b.id)} (${b.service_name})${b.final_price ? ` — Amount: NPR ${b.final_price}` : ''}.\n\n${publicConfig.payment_instructions || ''}${publicConfig.payment_qr_url ? `\n\nPayment QR: ${publicConfig.payment_qr_url}` : ''}\n\nPlease reply with your payment screenshot once done.`,
                              )}
                              target="_blank"
                              rel="noreferrer"
                              className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 hover:bg-emerald-700 px-2.5 py-1 text-[11px] font-semibold text-white"
                            >
                              <MessageCircle className="h-3 w-3" /> Share Payment Instructions on WhatsApp
                            </a>
                          </div>
                        </div>
                      </div>
                    )}

                    {/* Confirm Received Payment (WhatsApp QR / Bank / eSewa / Khalti / Cash) */}
                    {b.status === 'AWAITING_PAYMENT' && (
                      <div className="rounded-xl border border-emerald-300 bg-emerald-50/70 p-3 space-y-2.5">
                        <div>
                          <p className="font-bold text-emerald-900">
                            Confirm Received Payment (WhatsApp QR / Bank / eSewa / Khalti)
                          </p>
                          <p className="text-[11px] text-emerald-800/90 mt-0.5">
                            After verifying the customer&apos;s payment, record the transaction below to mark this
                            booking <strong>COMPLETED</strong> and notify both Customer and Technician.
                          </p>
                        </div>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                          <label className="space-y-1 text-[11px] font-semibold text-emerald-900">
                            <span>Payment Method</span>
                            <select
                              value={manualPayMethod}
                              onChange={(e) =>
                                setManualPayMethod(
                                  e.target.value as 'ESEWA' | 'KHALTI' | 'BANK_TRANSFER' | 'CASH',
                                )
                              }
                              className="w-full rounded-lg border border-emerald-300 bg-white px-2.5 py-1.5 text-xs font-normal text-hearth"
                            >
                              <option value="BANK_TRANSFER">Bank Transfer / QR</option>
                              <option value="ESEWA">eSewa</option>
                              <option value="KHALTI">Khalti</option>
                              <option value="CASH">Cash</option>
                            </select>
                          </label>
                          <label className="space-y-1 text-[11px] font-semibold text-emerald-900">
                            <span>Received Via</span>
                            <select
                              value={manualPayChannel}
                              onChange={(e) =>
                                setManualPayChannel(e.target.value as 'WHATSAPP' | 'PHONE' | 'IN_PERSON')
                              }
                              className="w-full rounded-lg border border-emerald-300 bg-white px-2.5 py-1.5 text-xs font-normal text-hearth"
                            >
                              <option value="WHATSAPP">WhatsApp QR / Screenshot</option>
                              <option value="PHONE">Phone Confirmation</option>
                              <option value="IN_PERSON">In Person</option>
                            </select>
                          </label>
                        </div>
                        <input
                          type="text"
                          placeholder="Transaction Reference / UTR / Txn ID (optional)"
                          value={manualPayRef}
                          onChange={(e) => setManualPayRef(e.target.value)}
                          className="w-full rounded-lg border border-emerald-300 bg-white px-2.5 py-1.5 text-xs"
                        />
                        <input
                          type="text"
                          placeholder="Payment note (optional)"
                          value={manualPayNote}
                          onChange={(e) => setManualPayNote(e.target.value)}
                          className="w-full rounded-lg border border-emerald-300 bg-white px-2.5 py-1.5 text-xs"
                        />
                        <div className="flex flex-wrap items-center gap-2">
                          <label className="inline-flex items-center gap-1.5 rounded-lg border border-dashed border-emerald-400 bg-white px-2.5 py-1.5 text-[11px] font-semibold text-emerald-800 hover:bg-emerald-50 cursor-pointer">
                            <Upload className="h-3.5 w-3.5" />
                            <span>{manualPayFile ? manualPayFile.name : 'Upload Transaction Receipt (Optional)'}</span>
                            <input
                              type="file"
                              accept="image/*"
                              className="hidden"
                              onChange={(e) => setManualPayFile(e.target.files?.[0] ?? null)}
                            />
                          </label>
                          {manualPayFile && (
                            <button
                              type="button"
                              onClick={() => setManualPayFile(null)}
                              className="text-[11px] font-semibold text-rose-600 hover:underline cursor-pointer"
                            >
                              Remove
                            </button>
                          )}
                        </div>
                        <button
                          type="button"
                          disabled={runAction.isPending}
                          onClick={() =>
                            askConfirm({
                              title: 'Confirm Customer Payment?',
                              message: `Mark Booking ${shortRef(b.id)} as PAID (NPR ${b.final_price || '0.00'} via ${manualPayMethod.replace('_', ' ')}${manualPayRef.trim() ? `, Ref: ${manualPayRef.trim()}` : ''}), record the technician earning (5% commission deducted), move the booking to COMPLETED, and send payment-completed updates to both Customer and Technician.`,
                              confirmLabel: 'Confirm Payment & Complete',
                              onConfirm: () => {
                                setConfirmState(null);
                                doAction(
                                  async () => {
                                    await adminApi.confirmManualPayment(b.id, {
                                      payment_method: manualPayMethod,
                                      channel: manualPayChannel,
                                      transaction_reference: manualPayRef.trim(),
                                      notes: manualPayNote.trim(),
                                      receipt_image: manualPayFile,
                                      idempotency_key: `manual-${b.id}-${Date.now()}`,
                                    });
                                    setManualPayRef('');
                                    setManualPayNote('');
                                    setManualPayFile(null);
                                  },
                                  'Payment confirmed! Booking completed and notifications sent to both Customer and Technician.',
                                );
                              },
                            })
                          }
                          className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 hover:bg-emerald-700 disabled:opacity-50 px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" /> Confirm Payment &amp; Complete Booking
                        </button>
                      </div>
                    )}
                  </div>
                </div>

                {/* Section 10: Hold, Customer Feedback/Complaint & Escalate */}
                <div className="rounded-2xl border border-hairline bg-white p-5 space-y-4 h-fit">
                  <h3 className="font-display text-sm font-bold text-hearth">
                    Hold Status, Feedback & Escalation
                  </h3>

                  {!isTerminal && (
                    <div className="flex gap-2">
                      <input
                        placeholder="Reason to place on hold"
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
                          onClick={() => {
                            if (!holdReason.trim()) {
                              setFeedback({ kind: 'err', text: 'Please enter a reason before placing on hold.' });
                              return;
                            }
                            askConfirm({
                              title: 'Place Booking On Hold?',
                              message: `Hold reason: "${holdReason.trim()}". You can resume it anytime.`,
                              confirmLabel: 'Place On Hold',
                              onConfirm: () => {
                                setConfirmState(null);
                                doAction(
                                  () => adminApi.holdBooking(b.id, holdReason.trim()),
                                  'Booking placed on hold.',
                                );
                              },
                            });
                          }}
                          className="inline-flex items-center gap-1 rounded-xl border border-hairline px-3 py-2 text-xs font-semibold text-hearth cursor-pointer"
                        >
                          <PauseCircle className="h-3.5 w-3.5" /> Hold
                        </button>
                      )}
                    </div>
                  )}

                  <div className="border-t border-hairline pt-3 space-y-2.5">
                    <p className="text-xs font-semibold text-slate-600">
                      Record Customer Feedback / Initial Complaint
                    </p>
                    <input
                      placeholder="Subject *"
                      value={complaintSubject}
                      onChange={(e) => setComplaintSubject(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-xs"
                    />
                    <textarea
                      rows={2}
                      placeholder="Full complaint or feedback details *"
                      value={complaintDesc}
                      onChange={(e) => setComplaintDesc(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-xs"
                    />
                    <div className="flex flex-wrap gap-2">
                      <button
                        type="button"
                        onClick={() => {
                          if (!complaintSubject.trim() || !complaintDesc.trim()) {
                            setFeedback({
                              kind: 'err',
                              text: 'Enter both a subject and details to record a complaint.',
                            });
                            return;
                          }
                          doAction(async () => {
                            await adminApi.submitComplaintForBooking(
                              b.id,
                              complaintSubject.trim(),
                              complaintDesc.trim(),
                            );
                            setComplaintSubject('');
                            setComplaintDesc('');
                          }, 'Complaint logged for Admin visibility.');
                        }}
                        className="rounded-xl border border-hairline px-3 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
                      >
                        Record Complaint
                      </button>

                      {['IN_PROGRESS', 'WORK_SUBMITTED', 'WORK_REJECTED', 'AWAITING_PAYMENT'].includes(
                        b.status,
                      ) && (
                        <button
                          type="button"
                          onClick={() =>
                            askConfirm({
                              title: 'Escalate Booking Dispute to Admin?',
                              message:
                                'Escalating marks the booking DISPUTED so an Administrator can mediate or authorize refunds.',
                              confirmLabel: 'Escalate Dispute',
                              danger: true,
                              onConfirm: () => {
                                setConfirmState(null);
                                doAction(
                                  () =>
                                    adminApi.disputeBooking(
                                      b.id,
                                      complaintDesc.trim() || 'Escalated by Customer Support',
                                    ),
                                  'Dispute escalated to Admin.',
                                );
                              },
                            })
                          }
                          className="inline-flex items-center gap-1 rounded-xl bg-rose-600 hover:bg-rose-700 px-3 py-2 text-xs font-semibold text-white cursor-pointer"
                        >
                          <ShieldAlert className="h-3.5 w-3.5" /> Escalate Dispute to Admin
                        </button>
                      )}
                    </div>
                  </div>
                </div>
              </div>
            )}

            {/* TAB 5: Communication History & Chronological Activity */}
            {tab === 'comms' && (
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
                <div className="space-y-4">
                  <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
                    <h3 className="font-display text-sm font-bold text-hearth">
                      Record WhatsApp / Phone Communication Outcome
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
                      placeholder="Outcome summary * (e.g. Customer confirmed 2 PM visit)"
                      value={commSummary}
                      onChange={(e) => setCommSummary(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                    <textarea
                      rows={2}
                      placeholder="Additional notes (optional)"
                      value={commNotes}
                      onChange={(e) => setCommNotes(e.target.value)}
                      className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
                    />
                    <button
                      type="button"
                      onClick={() => {
                        if (!commSummary.trim()) {
                          setFeedback({
                            kind: 'err',
                            text: 'Please enter a short summary of the communication outcome.',
                          });
                          return;
                        }
                        doAction(async () => {
                          await adminApi.supportLogCommunication(b.id, {
                            channel: commChannel,
                            party: commParty,
                            summary: commSummary.trim(),
                            notes: commNotes.trim(),
                          });
                          setCommSummary('');
                          setCommNotes('');
                        }, 'Saved communication outcome.');
                      }}
                      className="rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                    >
                      Save Communication Record
                    </button>
                  </div>

                  <div className="rounded-2xl border border-hairline bg-white p-5">
                    <h3 className="font-display text-sm font-bold text-hearth mb-3">
                      Communication History ({commHistoryEntries.length})
                    </h3>
                    {commHistoryEntries.length === 0 ? (
                      <p className="text-xs text-slate-400">No communication notes recorded yet.</p>
                    ) : (
                      <div className="space-y-2 max-h-64 overflow-y-auto">
                        {commHistoryEntries.map((log) => (
                          <div key={log.id} className="rounded-xl bg-surface-soft p-3 text-xs">
                            <div className="flex justify-between font-semibold text-hearth">
                              <span>{log.action.replaceAll('_', ' ')}</span>
                              <span className="text-slate-400">
                                {new Date(log.created_at).toLocaleString()}
                              </span>
                            </div>
                            {log.note && <p className="mt-1 text-slate-700">{log.note}</p>}
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                </div>

                <div className="rounded-2xl border border-hairline bg-white p-5 h-fit">
                  <h3 className="font-display text-sm font-bold text-hearth mb-3">
                    Chronological Booking Activity ({(historyQuery.data ?? []).length})
                  </h3>
                  <div className="space-y-2 max-h-[32rem] overflow-y-auto">
                    {(historyQuery.data ?? []).map((log) => (
                      <div key={log.id} className="rounded-xl border border-hairline p-3 text-xs space-y-1">
                        <div className="flex flex-wrap justify-between gap-1 font-semibold text-hearth">
                          <span>{log.action.replaceAll('_', ' ')}</span>
                          <span className="text-slate-400">{new Date(log.created_at).toLocaleString()}</span>
                        </div>
                        {log.note && <p className="text-slate-700">{log.note}</p>}
                        <div className="flex flex-wrap gap-1.5 pt-0.5 text-[10px]">
                          {log.decision_maker_name && (
                            <span className="rounded bg-primary-soft px-2 py-0.5 font-semibold text-primary">
                              Decision: {log.decision_maker_name}
                              {log.decision_maker_role ? ` (${log.decision_maker_role})` : ''}
                            </span>
                          )}
                          {(log.recorded_by_name || log.actor_name) && (
                            <span className="rounded bg-surface-soft px-2 py-0.5 font-semibold text-slate-600">
                              Recorded by: {log.recorded_by_name || log.actor_name}
                            </span>
                          )}
                          {log.communication_channel && (
                            <span className="rounded bg-amber-50 border border-amber-200 px-2 py-0.5 font-semibold text-amber-800">
                              {log.communication_channel}
                            </span>
                          )}
                          {log.decision_timestamp && (
                            <span className="rounded bg-slate-100 px-2 py-0.5 text-slate-500">
                              Decision time: {new Date(log.decision_timestamp).toLocaleString()}
                            </span>
                          )}
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            )}
          </>
        )}
      </DataState>

      <ConfirmModal
        open={Boolean(confirmState)}
        title={confirmState?.title ?? ''}
        message={confirmState?.message ?? ''}
        confirmLabel={confirmState?.confirmLabel ?? 'Confirm'}
        danger={confirmState?.danger}
        busy={runAction.isPending}
        onConfirm={() => confirmState?.onConfirm()}
        onCancel={() => setConfirmState(null)}
      />
    </div>
  );
}
