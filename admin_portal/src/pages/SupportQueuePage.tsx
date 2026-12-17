import { useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Plus, RefreshCw, ArrowRight, UserCheck } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatCard, StatusBadge } from '../components/ui';
import { useAuth } from '../auth/AuthContext';

const QUEUE_FILTERS = [
  { key: '', label: 'All Bookings' },
  { key: 'REQUESTED', label: 'New Requests' },
  { key: 'TECHNICIAN_ASSIGNED', label: 'Awaiting Tech Response' },
  { key: 'TECHNICIAN_DECLINED', label: 'Tech Declined' },
  { key: 'TECHNICIAN_ACCEPTED', label: 'Awaiting Estimate' },
  { key: 'ESTIMATE_RECEIVED', label: 'Estimate Review' },
  { key: 'AWAITING_CUSTOMER_APPROVAL', label: 'Awaiting Customer' },
  { key: 'CONFIRMED', label: 'Confirmed' },
  { key: 'IN_PROGRESS', label: 'In Progress' },
  { key: 'WORK_SUBMITTED', label: 'Work Submitted' },
  { key: 'AWAITING_PAYMENT', label: 'Awaiting Payment' },
  { key: 'ON_HOLD', label: 'On Hold' },
  { key: 'DISPUTED', label: 'Disputed' },
];

export function SupportQueuePage() {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const [statusFilter, setStatusFilter] = useState('');
  const [ownershipFilter, setOwnershipFilter] = useState<'ALL' | 'MINE' | 'UNASSIGNED'>('ALL');
  const [createOpen, setCreateOpen] = useState(false);

  const [sourceChannel, setSourceChannel] = useState<'PHONE' | 'WHATSAPP' | 'SUPPORT_CREATED'>('PHONE');
  const [customerPhone, setCustomerPhone] = useState('');
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [serviceId, setServiceId] = useState('');
  const [bookingType, setBookingType] = useState<'QUOTE_REQUIRED' | 'INSPECTION_FIRST'>('QUOTE_REQUIRED');
  const [urgency, setUrgency] = useState<'LOW' | 'NORMAL' | 'HIGH' | 'URGENT'>('NORMAL');
  const [problemName, setProblemName] = useState('');
  const [description, setDescription] = useState('');
  const [streetAddress, setStreetAddress] = useState('');
  const [wardNumber, setWardNumber] = useState('');
  const [landmark, setLandmark] = useState('');
  const [notes, setNotes] = useState('');
  const [formError, setFormError] = useState<string | null>(null);

  const summaryQuery = useQuery({
    queryKey: ['support-dashboard'],
    queryFn: adminApi.getSupportDashboard,
  });

  const bookingsQuery = useQuery({
    queryKey: ['support-bookings', statusFilter, ownershipFilter],
    queryFn: () =>
      adminApi.getBookings({
        status: statusFilter || undefined,
        assigned_to_me: ownershipFilter === 'MINE' ? true : undefined,
        unassigned_support: ownershipFilter === 'UNASSIGNED' ? true : undefined,
      }),
  });

  const servicesQuery = useQuery({
    queryKey: ['public-services-catalog'],
    queryFn: adminApi.getPublicServices,
  });

  const createMutation = useMutation({
    mutationFn: (payload: Record<string, unknown>) => adminApi.supportCreateBooking(payload),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['support-bookings'] }),
        queryClient.invalidateQueries({ queryKey: ['support-dashboard'] }),
      ]);
      setCreateOpen(false);
      setCustomerPhone('');
      setFirstName('');
      setLastName('');
      setProblemName('');
      setDescription('');
      setStreetAddress('');
      setWardNumber('');
      setLandmark('');
      setNotes('');
      setFormError(null);
    },
    onError: (err) => setFormError(extractErrorMessage(err)),
  });

  const claimMutation = useMutation({
    mutationFn: (id: string) => adminApi.supportClaimBooking(id, { takeover: true }),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['support-bookings'] }),
        queryClient.invalidateQueries({ queryKey: ['support-dashboard'] }),
      ]);
    },
  });

  const summary = summaryQuery.data;
  const bookings = bookingsQuery.data ?? [];
  const services = servicesQuery.data ?? [];

  const handleCreate = (e: FormEvent) => {
    e.preventDefault();
    setFormError(null);
    const chosenServiceId = serviceId || services[0]?.id;
    if (!customerPhone.trim() || !firstName.trim() || !chosenServiceId || !streetAddress.trim()) {
      setFormError('Customer phone, first name, service, and street address are required.');
      return;
    }
    createMutation.mutate({
      customer_phone: customerPhone.trim(),
      customer_first_name: firstName.trim(),
      customer_last_name: lastName.trim(),
      service_id: chosenServiceId,
      source_channel: sourceChannel,
      booking_type: bookingType,
      urgency,
      problem_name: problemName.trim(),
      description: description.trim(),
      street_address: streetAddress.trim(),
      ward_number: wardNumber ? Number(wardNumber) : null,
      location_landmark: landmark.trim(),
      customer_notes: notes.trim(),
    });
  };

  return (
    <div>
      <PageHeader
        title="Customer Support Operations Desk"
        subtitle="Manage incoming app, WhatsApp, and phone service requests from triage to completion."
        action={
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => {
                void summaryQuery.refetch();
                void bookingsQuery.refetch();
              }}
              className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2 text-sm font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
            >
              <RefreshCw className={`h-4 w-4 ${bookingsQuery.isFetching ? 'animate-spin' : ''}`} />
              Refresh
            </button>
            <button
              type="button"
              onClick={() => {
                setFormError(null);
                setCreateOpen(true);
              }}
              className="inline-flex items-center gap-1.5 rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-sm font-semibold text-white cursor-pointer"
            >
              <Plus className="h-4 w-4" />
              New Phone / WhatsApp Booking
            </button>
          </div>
        }
      />

      {summary && (
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3 mb-6">
          <StatCard label="New Requests" value={summary.requested} accent="amber" />
          <StatCard
            label="Tech Assignment"
            value={summary.technician_assigned + summary.technician_declined}
            hint={`${summary.technician_declined} declined`}
          />
          <StatCard
            label="Estimates / Approval"
            value={summary.estimate_received + summary.awaiting_customer_approval}
            accent="teal"
          />
          <StatCard label="In Progress" value={summary.in_progress} />
          <StatCard
            label="Review & Payment"
            value={summary.work_submitted + summary.awaiting_payment}
            accent="teal"
          />
          <StatCard
            label="Hold / Disputed"
            value={summary.on_hold + summary.disputed}
            hint={`${summary.open_complaints} complaints`}
            accent="red"
          />
        </div>
      )}

      <div className="flex flex-wrap items-center gap-3 mb-5">
        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
        >
          {QUEUE_FILTERS.map((f) => (
            <option key={f.key || 'ALL'} value={f.key}>
              {f.label}
            </option>
          ))}
        </select>

        <div className="inline-flex rounded-xl border border-hairline bg-white p-1">
          {(['ALL', 'MINE', 'UNASSIGNED'] as const).map((mode) => (
            <button
              key={mode}
              type="button"
              onClick={() => setOwnershipFilter(mode)}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold cursor-pointer ${
                ownershipFilter === mode ? 'bg-hearth text-white' : 'text-slate-600 hover:bg-surface-soft'
              }`}
            >
              {mode === 'ALL'
                ? 'All Queue'
                : mode === 'MINE'
                  ? `My Assigned (${summary?.my_assigned ?? 0})`
                  : `Unclaimed (${summary?.unassigned_support ?? 0})`}
            </button>
          ))}
        </div>
      </div>

      <DataState
        isLoading={bookingsQuery.isLoading}
        isError={bookingsQuery.isError}
        error={bookingsQuery.error ? extractErrorMessage(bookingsQuery.error) : undefined}
        isEmpty={bookings.length === 0}
        emptyMessage="No bookings match this Support queue filter."
      >
        <div className="space-y-3">
          {bookings.map((b) => (
            <div
              key={b.id}
              className="rounded-2xl border border-hairline bg-white p-5 flex flex-col lg:flex-row lg:items-center justify-between gap-4"
            >
              <div className="space-y-1.5 flex-1">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-mono text-xs font-bold text-slate-400">
                    #{b.id.slice(0, 8).toUpperCase()}
                  </span>
                  <h3 className="font-display text-base font-bold text-hearth">{b.service_name}</h3>
                  <StatusBadge status={b.status} />
                  {b.source_channel && (
                    <span className="rounded-md bg-surface-soft px-2 py-0.5 text-[11px] font-semibold text-hearth">
                      {b.source_channel}
                    </span>
                  )}
                  {b.urgency && (
                    <span className="rounded-md bg-amber-50 px-2 py-0.5 text-[11px] font-semibold text-amber-800">
                      {b.urgency}
                    </span>
                  )}
                </div>
                <p className="text-sm text-slate-700">
                  <strong>{b.customer_name}</strong> ({b.customer_phone}) &bull; Tech:{' '}
                  <strong>{b.technician_name || 'Unassigned'}</strong>
                  {b.assigned_support_name && (
                    <span className="text-xs text-primary font-semibold ml-2">
                      Owner: {b.assigned_support_name}
                    </span>
                  )}
                </p>
                <p className="text-xs text-slate-500">
                  {b.problem_name ? `${b.problem_name} • ` : ''}
                  {b.address.street_address}, {b.address.city}
                  {b.address.ward_number ? `-${b.address.ward_number}` : ''}
                  {b.preferred_datetime
                    ? ` • Preferred: ${new Date(b.preferred_datetime).toLocaleString()}`
                    : ''}
                </p>
              </div>

              <div className="flex flex-wrap items-center gap-2 shrink-0">
                {(!b.assigned_support_id || b.assigned_support_id !== user?.id) && (
                  <button
                    type="button"
                    disabled={claimMutation.isPending}
                    onClick={() => claimMutation.mutate(b.id)}
                    className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
                  >
                    <UserCheck className="h-3.5 w-3.5" />
                    {b.assigned_support_id ? 'Take Over' : 'Claim'}
                  </button>
                )}
                <Link
                  to={`/support/bookings/${b.id}`}
                  className="inline-flex items-center gap-1.5 rounded-xl bg-hearth hover:bg-primary px-4 py-2 text-xs font-semibold text-white transition-colors"
                >
                  Open Workspace <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>
            </div>
          ))}
        </div>
      </DataState>

      <Modal
        open={createOpen}
        title="Create Booking (Phone / WhatsApp)"
        onClose={() => setCreateOpen(false)}
      >
        <form onSubmit={handleCreate} className="space-y-3">
          {formError && (
            <div className="rounded-xl bg-rose-50 border border-rose-200 px-3 py-2 text-xs text-rose-700">
              {formError}
            </div>
          )}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Channel</label>
              <select
                value={sourceChannel}
                onChange={(e) =>
                  setSourceChannel(e.target.value as 'PHONE' | 'WHATSAPP' | 'SUPPORT_CREATED')
                }
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              >
                <option value="PHONE">Phone Call</option>
                <option value="WHATSAPP">WhatsApp</option>
                <option value="SUPPORT_CREATED">Support Created</option>
              </select>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Customer Phone *
              </label>
              <input
                type="text"
                placeholder="98XXXXXXXX"
                value={customerPhone}
                onChange={(e) => setCustomerPhone(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">First Name *</label>
              <input
                type="text"
                value={firstName}
                onChange={(e) => setFirstName(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Last Name</label>
              <input
                type="text"
                value={lastName}
                onChange={(e) => setLastName(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Service *</label>
              <select
                value={serviceId || services[0]?.id || ''}
                onChange={(e) => setServiceId(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              >
                {services.map((s) => (
                  <option key={s.id} value={s.id}>
                    {s.name}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Booking Type</label>
              <select
                value={bookingType}
                onChange={(e) =>
                  setBookingType(e.target.value as 'QUOTE_REQUIRED' | 'INSPECTION_FIRST')
                }
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              >
                <option value="QUOTE_REQUIRED">Price Estimate Required</option>
                <option value="INSPECTION_FIRST">Inspection First</option>
              </select>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Urgency</label>
              <select
                value={urgency}
                onChange={(e) =>
                  setUrgency(e.target.value as 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT')
                }
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              >
                <option value="LOW">Low</option>
                <option value="NORMAL">Normal</option>
                <option value="HIGH">High</option>
                <option value="URGENT">Urgent</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">Problem Name</label>
            <input
              type="text"
              placeholder="e.g., Kitchen sink pipe leak"
              value={problemName}
              onChange={(e) => setProblemName(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="sm:col-span-2">
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Street Address *
              </label>
              <input
                type="text"
                placeholder="e.g., Tulsipur Chowk, Ghorahi"
                value={streetAddress}
                onChange={(e) => setStreetAddress(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Ward #</label>
              <input
                type="number"
                value={wardNumber}
                onChange={(e) => setWardNumber(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">
              Landmark / Directions
            </label>
            <input
              type="text"
              value={landmark}
              onChange={(e) => setLandmark(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">
              Problem Description & Notes
            </label>
            <textarea
              rows={2}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">
              Internal / Important Notes
            </label>
            <input
              type="text"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>

          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              onClick={() => setCreateOpen(false)}
              className="rounded-xl border border-hairline px-4 py-2 text-sm font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={createMutation.isPending}
              className="rounded-xl bg-primary hover:bg-primary-dark px-5 py-2 text-sm font-semibold text-white cursor-pointer"
            >
              {createMutation.isPending ? 'Creating...' : 'Create Managed Booking'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
