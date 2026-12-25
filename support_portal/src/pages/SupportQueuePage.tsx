import { useMemo, useState, type FormEvent } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  ArrowRight,
  CalendarClock,
  CheckCircle2,
  MessageCircle,
  Phone,
  Plus,
  RefreshCw,
  Search,
  UserCheck,
} from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { useAuth } from '../auth/AuthContext';
import {
  DataState,
  Modal,
  PageHeader,
  StatCard,
  StatusBadge,
  formatStatusLabel,
} from '../components/ui';

type QueueView =
  | 'ALL'
  | 'REQUESTED'
  | 'UNCLAIMED'
  | 'ASSIGN_NEEDED'
  | 'TECHNICIAN_ASSIGNED'
  | 'ESTIMATE_NEEDED'
  | 'AWAITING_CUSTOMER_APPROVAL'
  | 'UPCOMING'
  | 'IN_PROGRESS'
  | 'WORK_SUBMITTED'
  | 'AWAITING_PAYMENT'
  | 'DISPUTED';

const QUEUE_META: Record<QueueView, { title: string; subtitle: string }> = {
  ALL: {
    title: 'Support Dashboard',
    subtitle: 'See what needs attention today, search any booking, or register a Phone/WhatsApp request.',
  },
  REQUESTED: {
    title: 'New Requests',
    subtitle: 'Recently submitted requests waiting for Support review and customer contact.',
  },
  UNCLAIMED: {
    title: 'Unclaimed Requests',
    subtitle: 'Requests not yet claimed by a Support officer.',
  },
  ASSIGN_NEEDED: {
    title: 'Needs Technician',
    subtitle: 'Bookings ready to assign or reassign to a verified technician.',
  },
  TECHNICIAN_ASSIGNED: {
    title: 'Awaiting Technician Response',
    subtitle: 'Assigned jobs waiting for technician confirmation.',
  },
  ESTIMATE_NEEDED: {
    title: 'Awaiting Estimate',
    subtitle: 'Accepted bookings or completed inspections ready for a Price Estimate.',
  },
  AWAITING_CUSTOMER_APPROVAL: {
    title: 'Awaiting Customer Approval',
    subtitle: 'Price Estimates sent to customers awaiting approval.',
  },
  UPCOMING: {
    title: 'Upcoming Visits',
    subtitle: 'Confirmed appointments and scheduled on-site inspections.',
  },
  IN_PROGRESS: {
    title: 'In Progress',
    subtitle: 'Active jobs currently being worked on.',
  },
  WORK_SUBMITTED: {
    title: 'Work Submitted',
    subtitle: 'Completed work waiting for review confirmation before payment.',
  },
  AWAITING_PAYMENT: {
    title: 'Payment Pending',
    subtitle: 'Approved work waiting for customer payment confirmation.',
  },
  DISPUTED: {
    title: 'Disputed Bookings',
    subtitle: 'Escalated bookings awaiting Admin review.',
  },
};

const STATUS_FILTER_OPTIONS = [
  'REQUESTED',
  'TECHNICIAN_ASSIGNED',
  'TECHNICIAN_ACCEPTED',
  'TECHNICIAN_DECLINED',
  'INSPECTION_SCHEDULED',
  'INSPECTION_COMPLETED',
  'ESTIMATE_RECEIVED',
  'AWAITING_CUSTOMER_APPROVAL',
  'CONFIRMED',
  'IN_PROGRESS',
  'WORK_SUBMITTED',
  'AWAITING_PAYMENT',
  'ON_HOLD',
  'COMPLETED',
  'DISPUTED',
];

function shortRef(id: string): string {
  return `#${id.slice(0, 8).toUpperCase()}`;
}

function isSameDay(iso: string | null | undefined, refDate: Date): boolean {
  if (!iso) return false;
  const d = new Date(iso);
  return (
    d.getFullYear() === refDate.getFullYear() &&
    d.getMonth() === refDate.getMonth() &&
    d.getDate() === refDate.getDate()
  );
}

function formatWaLink(phone: string, text: string): string {
  const digits = phone.replace(/[^\d]/g, '');
  const full = digits.startsWith('977') ? digits : `977${digits.replace(/^0+/, '')}`;
  return `https://wa.me/${full}?text=${encodeURIComponent(text)}`;
}

export function SupportQueuePage() {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const [searchParams, setSearchParams] = useSearchParams();
  const activeQueue = (searchParams.get('queue') as QueueView) || 'ALL';

  const [searchText, setSearchText] = useState('');
  const [statusFilter, setStatusFilter] = useState('');
  const [serviceFilter, setServiceFilter] = useState('');
  const [techFilter, setTechFilter] = useState('');
  const [dateFilter, setDateFilter] = useState<'ALL' | 'TODAY' | 'LAST_7_DAYS'>('ALL');
  const [ownershipFilter, setOwnershipFilter] = useState<'ALL' | 'MINE' | 'UNASSIGNED'>('ALL');
  const [toast, setToast] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);

  // Create Booking Modal state
  const [createOpen, setCreateOpen] = useState(false);
  const [sourceChannel, setSourceChannel] = useState<'PHONE' | 'WHATSAPP' | 'SUPPORT_CREATED'>('WHATSAPP');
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
    queryKey: ['support-bookings', ownershipFilter],
    queryFn: () =>
      adminApi.getBookings({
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
    onSuccess: async (created) => {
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
      setToast({
        kind: 'ok',
        text: `Booking ${shortRef(created.id)} created and added to the queue.`,
      });
    },
    onError: (err) => setFormError(extractErrorMessage(err)),
  });

  const claimMutation = useMutation({
    mutationFn: (id: string) => adminApi.supportClaimBooking(id, { takeover: true }),
    onSuccess: async (updated) => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['support-bookings'] }),
        queryClient.invalidateQueries({ queryKey: ['support-dashboard'] }),
      ]);
      setToast({
        kind: 'ok',
        text: `Booking ${shortRef(updated.id)} is now assigned to you.`,
      });
    },
    onError: (err) => setToast({ kind: 'err', text: extractErrorMessage(err) }),
  });

  const summary = summaryQuery.data;
  const allBookings = useMemo(() => bookingsQuery.data ?? [], [bookingsQuery.data]);
  const services = useMemo(() => servicesQuery.data ?? [], [servicesQuery.data]);

  const uniqueTechnicians = useMemo(() => {
    const names = new Set<string>();
    for (const b of allBookings) {
      if (b.technician_name) names.add(b.technician_name);
    }
    return Array.from(names).sort();
  }, [allBookings]);

  const filteredBookings = useMemo(() => {
    const now = new Date();
    const sevenDaysAgo = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
    const q = searchText.trim().toLowerCase();

    return allBookings.filter((b) => {
      // 1. Sidebar queue view filter
      if (activeQueue === 'REQUESTED' && b.status !== 'REQUESTED') return false;
      if (
        activeQueue === 'UNCLAIMED' &&
        (b.assigned_support_id !== null || ['COMPLETED', 'CANCELLED'].includes(b.status))
      ) {
        return false;
      }
      if (
        activeQueue === 'ASSIGN_NEEDED' &&
        !['REQUESTED', 'TECHNICIAN_DECLINED'].includes(b.status)
      ) {
        return false;
      }
      if (activeQueue === 'TECHNICIAN_ASSIGNED' && b.status !== 'TECHNICIAN_ASSIGNED') return false;
      if (
        activeQueue === 'ESTIMATE_NEEDED' &&
        !['TECHNICIAN_ACCEPTED', 'INSPECTION_COMPLETED', 'ESTIMATE_RECEIVED'].includes(b.status)
      ) {
        return false;
      }
      if (
        activeQueue === 'AWAITING_CUSTOMER_APPROVAL' &&
        !['AWAITING_CUSTOMER_APPROVAL', 'QUOTATION_SENT'].includes(b.status)
      ) {
        return false;
      }
      if (
        activeQueue === 'UPCOMING' &&
        !['CONFIRMED', 'INSPECTION_SCHEDULED'].includes(b.status)
      ) {
        return false;
      }
      if (activeQueue === 'IN_PROGRESS' && b.status !== 'IN_PROGRESS') return false;
      if (activeQueue === 'WORK_SUBMITTED' && b.status !== 'WORK_SUBMITTED') return false;
      if (activeQueue === 'AWAITING_PAYMENT' && b.status !== 'AWAITING_PAYMENT') return false;
      if (activeQueue === 'DISPUTED' && b.status !== 'DISPUTED') return false;

      // 2. Explicit dropdown filters
      if (statusFilter && b.status !== statusFilter) return false;
      if (serviceFilter && b.service_name !== serviceFilter) return false;
      if (techFilter === '__UNASSIGNED__' && b.technician_name) return false;
      if (techFilter && techFilter !== '__UNASSIGNED__' && b.technician_name !== techFilter) {
        return false;
      }
      if (dateFilter === 'TODAY' && !isSameDay(b.created_at, now)) return false;
      if (dateFilter === 'LAST_7_DAYS' && new Date(b.created_at) < sevenDaysAgo) return false;

      // 3. Search
      if (q) {
        const hay = [
          b.id,
          shortRef(b.id),
          b.customer_name,
          b.customer_phone,
          b.service_name,
          b.problem_name,
          b.technician_name,
          b.address.street_address,
        ]
          .join(' ')
          .toLowerCase();
        if (!hay.includes(q)) return false;
      }

      return true;
    });
  }, [allBookings, activeQueue, statusFilter, serviceFilter, techFilter, dateFilter, searchText]);

  const setQueue = (q: QueueView) => {
    setStatusFilter('');
    if (q === 'ALL') setSearchParams({});
    else setSearchParams({ queue: q });
  };

  const hasActiveFilters =
    activeQueue !== 'ALL' ||
    Boolean(searchText) ||
    Boolean(statusFilter) ||
    Boolean(serviceFilter) ||
    Boolean(techFilter) ||
    dateFilter !== 'ALL' ||
    ownershipFilter !== 'ALL';

  const resetAllFilters = () => {
    setSearchText('');
    setStatusFilter('');
    setServiceFilter('');
    setTechFilter('');
    setDateFilter('ALL');
    setOwnershipFilter('ALL');
    setSearchParams({});
  };

  const handleCreate = (e: FormEvent) => {
    e.preventDefault();
    setFormError(null);
    const chosenServiceId = serviceId || services[0]?.id;
    if (!customerPhone.trim() || !chosenServiceId || !streetAddress.trim()) {
      setFormError('Please fill in Registered Customer Phone, Service, and Street Address.');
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
      customer_notes: notes.trim(),
      street_address: streetAddress.trim(),
      ward_number: wardNumber ? Number(wardNumber) : null,
      location_landmark: landmark.trim(),
      city: 'Ghorahi',
      district: 'Dang',
    });
  };

  const meta = QUEUE_META[activeQueue] ?? QUEUE_META.ALL;

  return (
    <div className="space-y-5">
      <PageHeader
        title={meta.title}
        subtitle={meta.subtitle}
        action={
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => {
                void bookingsQuery.refetch();
                void summaryQuery.refetch();
              }}
              className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft transition cursor-pointer"
            >
              <RefreshCw
                className={`h-3.5 w-3.5 ${bookingsQuery.isFetching ? 'animate-spin' : ''}`}
              />
              Refresh
            </button>
            <button
              type="button"
              onClick={() => {
                setFormError(null);
                setCreateOpen(true);
              }}
              className="inline-flex items-center gap-1.5 rounded-xl bg-accent hover:bg-amber-600 px-4 py-2 text-xs font-semibold text-white transition cursor-pointer"
            >
              <Plus className="h-4 w-4" />
              New Booking
            </button>
          </div>
        }
      />

      {toast && (
        <div
          role="status"
          className={`flex items-center justify-between gap-3 rounded-xl border px-4 py-2.5 text-sm ${
            toast.kind === 'ok'
              ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
              : 'border-rose-200 bg-rose-50 text-rose-700'
          }`}
        >
          <span>{toast.text}</span>
          <button
            type="button"
            onClick={() => setToast(null)}
            className="text-xs font-semibold underline cursor-pointer"
          >
            Dismiss
          </button>
        </div>
      )}

      {/* Simple Summary Cards — shown on main Dashboard only */}
      {activeQueue === 'ALL' && summary && (
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-3.5">
          <button
            type="button"
            onClick={() => setQueue('REQUESTED')}
            className="text-left cursor-pointer"
          >
            <StatCard label="New Requests" value={summary.requested} accent="amber" />
          </button>
          <button
            type="button"
            onClick={() => setQueue('ASSIGN_NEEDED')}
            className="text-left cursor-pointer"
          >
            <StatCard
              label="Needs Technician"
              value={summary.requested + summary.technician_declined}
              accent={summary.technician_declined > 0 ? 'red' : 'teal'}
            />
          </button>
          <button
            type="button"
            onClick={() => setQueue('AWAITING_CUSTOMER_APPROVAL')}
            className="text-left cursor-pointer"
          >
            <StatCard
              label="Awaiting Approval"
              value={summary.awaiting_customer_approval}
              accent="teal"
            />
          </button>
          <button
            type="button"
            onClick={() => setQueue('AWAITING_PAYMENT')}
            className="text-left cursor-pointer"
          >
            <StatCard
              label="Payment Pending"
              value={summary.awaiting_payment}
              accent={summary.awaiting_payment > 0 ? 'amber' : false}
            />
          </button>
        </div>
      )}

      {/* Search & Filters */}
      <div className="rounded-2xl border border-hairline bg-white p-4 space-y-3">
        <div className="grid grid-cols-1 md:grid-cols-12 gap-2.5">
          <div className="relative md:col-span-5">
            <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={searchText}
              onChange={(e) => setSearchText(e.target.value)}
              placeholder="Search booking #, customer name, phone, or service..."
              className="w-full rounded-xl border border-hairline bg-surface-soft/50 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/15"
            />
          </div>

          <div className="md:col-span-2">
            <select
              aria-label="Filter by status"
              value={statusFilter}
              onChange={(e) => {
                setStatusFilter(e.target.value);
                if (e.target.value && activeQueue !== 'ALL') {
                  setSearchParams({});
                }
              }}
              className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="">All Statuses</option>
              {STATUS_FILTER_OPTIONS.map((st) => (
                <option key={st} value={st}>
                  {formatStatusLabel(st)}
                </option>
              ))}
            </select>
          </div>

          <div className="md:col-span-2">
            <select
              aria-label="Filter by service"
              value={serviceFilter}
              onChange={(e) => setServiceFilter(e.target.value)}
              className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="">All Services</option>
              {services.map((s) => (
                <option key={s.id} value={s.name}>
                  {s.name}
                </option>
              ))}
            </select>
          </div>

          <div className="md:col-span-3 flex gap-2">
            <select
              aria-label="Filter by technician"
              value={techFilter}
              onChange={(e) => setTechFilter(e.target.value)}
              className="flex-1 min-w-0 rounded-xl border border-hairline bg-white px-2.5 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="">All Techs</option>
              <option value="__UNASSIGNED__">Unassigned</option>
              {uniqueTechnicians.map((name) => (
                <option key={name} value={name}>
                  {name}
                </option>
              ))}
            </select>
            <select
              aria-label="Filter by date"
              value={dateFilter}
              onChange={(e) => setDateFilter(e.target.value as 'ALL' | 'TODAY' | 'LAST_7_DAYS')}
              className="rounded-xl border border-hairline bg-white px-2.5 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="ALL">Any Date</option>
              <option value="TODAY">Today</option>
              <option value="LAST_7_DAYS">7 Days</option>
            </select>
          </div>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-hairline/70">
          <div className="flex flex-wrap items-center gap-1.5">
            {(
              [
                ['ALL', 'All'],
                ['MINE', `Mine (${summary?.my_assigned ?? 0})`],
                ['UNASSIGNED', `Unclaimed (${summary?.unassigned_support ?? 0})`],
              ] as const
            ).map(([k, lbl]) => (
              <button
                key={k}
                type="button"
                onClick={() => setOwnershipFilter(k)}
                className={`rounded-full px-3 py-1 text-xs font-semibold transition cursor-pointer ${
                  ownershipFilter === k
                    ? 'bg-hearth text-white'
                    : 'bg-surface-soft text-slate-700 hover:bg-primary-soft'
                }`}
              >
                {lbl}
              </button>
            ))}
          </div>

          <div className="flex items-center gap-3 text-xs text-slate-500">
            <span className="tabular-nums font-medium">
              {filteredBookings.length} booking{filteredBookings.length === 1 ? '' : 's'}
            </span>
            {hasActiveFilters && (
              <button
                type="button"
                onClick={resetAllFilters}
                className="font-semibold text-primary hover:underline cursor-pointer"
              >
                Reset Filters
              </button>
            )}
          </div>
        </div>
      </div>

      {/* Main Bookings Table (Desktop) + Card List (Mobile/Tablet) */}
      <DataState
        isLoading={bookingsQuery.isLoading}
        isError={bookingsQuery.isError}
        error={bookingsQuery.error}
        isEmpty={filteredBookings.length === 0}
        emptyMessage="No bookings match your current view or filters."
      >
        <div className="hidden lg:block overflow-x-auto rounded-2xl border border-hairline bg-white">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-hairline bg-surface-soft/70 text-[11px] font-bold uppercase tracking-wider text-slate-500">
                <th className="py-3 px-4">Booking</th>
                <th className="py-3 px-4">Customer</th>
                <th className="py-3 px-4">Service</th>
                <th className="py-3 px-4">Technician</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-hairline text-sm">
              {filteredBookings.map((b) => {
                const isMine = b.assigned_support_id === user?.id;
                const urgent =
                  b.urgency === 'URGENT' ||
                  b.status === 'TECHNICIAN_DECLINED' ||
                  b.status === 'DISPUTED';
                return (
                  <tr
                    key={b.id}
                    className={`hover:bg-canvas/80 transition-colors ${
                      urgent ? 'bg-rose-50/30' : ''
                    }`}
                  >
                    <td className="py-3 px-4 align-middle whitespace-nowrap">
                      <Link
                        to={`/bookings/${b.id}`}
                        className="font-mono text-xs font-bold text-primary hover:underline"
                      >
                        {shortRef(b.id)}
                      </Link>
                      {b.urgency === 'URGENT' || b.urgency === 'HIGH' ? (
                        <span className="ml-1.5 rounded bg-rose-100 px-1.5 py-0.5 text-[10px] font-bold text-rose-700">
                          {b.urgency}
                        </span>
                      ) : null}
                      {b.scheduled_appointment_at && (
                        <div className="mt-0.5 flex items-center gap-1 text-[11px] text-primary">
                          <CalendarClock className="h-3 w-3 shrink-0" />
                          {new Date(b.scheduled_appointment_at).toLocaleDateString()}
                        </div>
                      )}
                    </td>

                    <td className="py-3 px-4 align-middle">
                      <div className="flex items-center justify-between gap-2">
                        <div className="min-w-0">
                          <div className="font-semibold text-hearth truncate">{b.customer_name}</div>
                          <div className="text-xs text-slate-500 tabular-nums">
                            {b.customer_phone}
                          </div>
                        </div>
                        <div className="flex items-center gap-1 shrink-0">
                          <a
                            href={`tel:${b.customer_phone}`}
                            title={`Call ${b.customer_name}`}
                            aria-label={`Call ${b.customer_name}`}
                            className="rounded-lg border border-hairline p-1.5 text-hearth hover:bg-surface-soft"
                          >
                            <Phone className="h-3.5 w-3.5 text-primary" />
                          </a>
                          <a
                            href={formatWaLink(
                              b.customer_phone,
                              `Namaste ${b.customer_name}, GHARSEWA Support contacting you regarding Booking ${shortRef(b.id)} (${b.service_name}).`,
                            )}
                            target="_blank"
                            rel="noreferrer"
                            title={`WhatsApp ${b.customer_name}`}
                            aria-label={`WhatsApp ${b.customer_name}`}
                            className="rounded-lg bg-emerald-50 border border-emerald-200 p-1.5 text-emerald-700 hover:bg-emerald-100"
                          >
                            <MessageCircle className="h-3.5 w-3.5" />
                          </a>
                        </div>
                      </div>
                    </td>

                    <td className="py-3 px-4 align-middle max-w-[240px]">
                      <div className="font-medium text-hearth truncate">{b.service_name}</div>
                      <div className="text-xs text-slate-500 truncate">
                        {b.problem_name || b.description || `${b.address.city}`}
                      </div>
                    </td>

                    <td className="py-3 px-4 align-middle whitespace-nowrap">
                      {b.technician_name ? (
                        <span className="text-xs font-medium text-hearth">{b.technician_name}</span>
                      ) : (
                        <span className="text-xs font-medium text-amber-700">Unassigned</span>
                      )}
                    </td>

                    <td className="py-3 px-4 align-middle whitespace-nowrap">
                      <StatusBadge status={b.status} />
                      <div className="text-[11px] text-slate-400 mt-0.5">
                        {b.assigned_support_name
                          ? isMine
                            ? 'Owner: You'
                            : b.assigned_support_name
                          : 'Unclaimed'}
                      </div>
                    </td>

                    <td className="py-3 px-4 align-middle text-right whitespace-nowrap">
                      <div className="inline-flex items-center gap-1.5">
                        {!isMine && (
                          <button
                            type="button"
                            disabled={claimMutation.isPending}
                            onClick={() => claimMutation.mutate(b.id)}
                            className="inline-flex items-center gap-1 rounded-lg border border-hairline bg-white px-2.5 py-1.5 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
                          >
                            <UserCheck className="h-3.5 w-3.5" />
                            {b.assigned_support_id ? 'Take Over' : 'Claim'}
                          </button>
                        )}
                        <Link
                          to={`/bookings/${b.id}`}
                          className="inline-flex items-center gap-1 rounded-lg bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white transition-colors"
                        >
                          Open <ArrowRight className="h-3.5 w-3.5" />
                        </Link>
                      </div>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>

        {/* Mobile / Tablet Responsive Cards */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-3 lg:hidden">
          {filteredBookings.map((b) => {
            const isMine = b.assigned_support_id === user?.id;
            return (
              <div
                key={b.id}
                className="rounded-2xl border border-hairline bg-white p-4 flex flex-col justify-between gap-3"
              >
                <div className="space-y-1">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="font-mono text-xs font-bold text-primary">
                      {shortRef(b.id)}
                    </span>
                    <StatusBadge status={b.status} />
                  </div>
                  <h3 className="font-display text-base font-bold text-hearth">{b.service_name}</h3>
                  <p className="text-xs text-slate-600">
                    <strong>{b.customer_name}</strong> · {b.customer_phone}
                  </p>
                  <p className="text-xs text-slate-500">
                    Tech: {b.technician_name || 'Unassigned'} ·{' '}
                    {b.assigned_support_name ? (isMine ? 'You' : b.assigned_support_name) : 'Unclaimed'}
                  </p>
                </div>

                <div className="flex flex-wrap items-center justify-between gap-2 border-t border-hairline pt-3">
                  <div className="flex items-center gap-1.5">
                    <a
                      href={`tel:${b.customer_phone}`}
                      aria-label={`Call ${b.customer_name}`}
                      className="rounded-lg border border-hairline p-2 text-hearth"
                    >
                      <Phone className="h-3.5 w-3.5 text-primary" />
                    </a>
                    <a
                      href={formatWaLink(
                        b.customer_phone,
                        `Namaste ${b.customer_name}, GHARSEWA Support regarding Booking ${shortRef(b.id)}.`,
                      )}
                      target="_blank"
                      rel="noreferrer"
                      aria-label={`WhatsApp ${b.customer_name}`}
                      className="rounded-lg bg-emerald-600 p-2 text-white"
                    >
                      <MessageCircle className="h-3.5 w-3.5" />
                    </a>
                  </div>
                  <div className="flex items-center gap-1.5">
                    {!isMine && (
                      <button
                        type="button"
                        disabled={claimMutation.isPending}
                        onClick={() => claimMutation.mutate(b.id)}
                        className="rounded-lg border border-hairline px-2.5 py-1.5 text-xs font-semibold text-hearth cursor-pointer"
                      >
                        {b.assigned_support_id ? 'Take Over' : 'Claim'}
                      </button>
                    )}
                    <Link
                      to={`/bookings/${b.id}`}
                      className="inline-flex items-center gap-1 rounded-lg bg-hearth px-3 py-1.5 text-xs font-semibold text-white"
                    >
                      Open <ArrowRight className="h-3.5 w-3.5" />
                    </Link>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </DataState>

      {/* Create Booking Modal (Phone / WhatsApp Intake) */}
      <Modal
        open={createOpen}
        title="New Phone / WhatsApp Booking"
        onClose={() => setCreateOpen(false)}
      >
        <form onSubmit={handleCreate} className="space-y-4">
          {formError && (
            <div className="rounded-xl border border-rose-200 bg-rose-50 px-3.5 py-2.5 text-xs text-rose-700">
              {formError}
            </div>
          )}

          {/* Group 1: Customer & Channel */}
          <div className="rounded-xl border border-hairline bg-surface-soft/50 p-3.5 space-y-3">
            <div>
              <p className="text-xs font-bold uppercase tracking-wider text-hearth">
                1. Registered Customer
              </p>
              <p className="text-[11px] text-slate-500 mt-0.5">
                Enter the phone number of an existing registered customer account.
              </p>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Request Channel *
                </label>
                <select
                  value={sourceChannel}
                  onChange={(e) =>
                    setSourceChannel(e.target.value as 'PHONE' | 'WHATSAPP' | 'SUPPORT_CREATED')
                  }
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                >
                  <option value="WHATSAPP">WhatsApp</option>
                  <option value="PHONE">Phone Call</option>
                  <option value="SUPPORT_CREATED">Other / Walk-in</option>
                </select>
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Phone Number *
                </label>
                <input
                  required
                  placeholder="98XXXXXXXX"
                  value={customerPhone}
                  onChange={(e) => setCustomerPhone(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  First Name (Optional)
                </label>
                <input
                  placeholder="e.g. Sita"
                  value={firstName}
                  onChange={(e) => setFirstName(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Last Name (Optional)
                </label>
                <input
                  placeholder="e.g. Pun"
                  value={lastName}
                  onChange={(e) => setLastName(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
            </div>
          </div>

          {/* Group 2: Service & Issue */}
          <div className="rounded-xl border border-hairline bg-surface-soft/50 p-3.5 space-y-3">
            <p className="text-xs font-bold uppercase tracking-wider text-hearth">
              2. Service & Problem
            </p>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Service *</label>
              <select
                value={serviceId || services[0]?.id || ''}
                onChange={(e) => setServiceId(e.target.value)}
                className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
              >
                {services.map((s) => (
                  <option key={s.id} value={s.id}>
                    {s.category_name} — {s.name}
                  </option>
                ))}
              </select>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Booking Type
                </label>
                <select
                  value={bookingType}
                  onChange={(e) =>
                    setBookingType(e.target.value as 'QUOTE_REQUIRED' | 'INSPECTION_FIRST')
                  }
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                >
                  <option value="QUOTE_REQUIRED">Estimate First</option>
                  <option value="INSPECTION_FIRST">On-Site Inspection First</option>
                </select>
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">Urgency</label>
                <select
                  value={urgency}
                  onChange={(e) =>
                    setUrgency(e.target.value as 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT')
                  }
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                >
                  <option value="LOW">Low</option>
                  <option value="NORMAL">Normal</option>
                  <option value="HIGH">High</option>
                  <option value="URGENT">Urgent</option>
                </select>
              </div>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Problem Summary (Optional)
              </label>
              <input
                placeholder="e.g. Water leakage under kitchen sink"
                value={problemName}
                onChange={(e) => setProblemName(e.target.value)}
                className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Description (Optional)
              </label>
              <textarea
                rows={2}
                placeholder="Details shared by the customer..."
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
              />
            </div>
          </div>

          {/* Group 3: Service Address */}
          <div className="rounded-xl border border-hairline bg-surface-soft/50 p-3.5 space-y-3">
            <p className="text-xs font-bold uppercase tracking-wider text-hearth">
              3. Location (Ghorahi, Dang)
            </p>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <div className="sm:col-span-2">
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Street / Tole *
                </label>
                <input
                  required
                  placeholder="e.g. Tulsipur Chowk, Main Road"
                  value={streetAddress}
                  onChange={(e) => setStreetAddress(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">Ward</label>
                <input
                  type="number"
                  min={1}
                  max={19}
                  placeholder="1-19"
                  value={wardNumber}
                  onChange={(e) => setWardNumber(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Nearby Landmark (Optional)
                </label>
                <input
                  placeholder="e.g. Opposite Siddhartha Bank"
                  value={landmark}
                  onChange={(e) => setLandmark(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Call / Visit Note (Optional)
                </label>
                <input
                  placeholder="e.g. Available after 2 PM"
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
            </div>
          </div>

          <div className="flex justify-end gap-2.5 pt-1">
            <button
              type="button"
              onClick={() => setCreateOpen(false)}
              className="rounded-xl border border-hairline px-4 py-2 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={createMutation.isPending}
              className="inline-flex items-center gap-1.5 rounded-xl bg-hearth hover:bg-primary px-5 py-2 text-xs font-semibold text-white cursor-pointer disabled:opacity-60"
            >
              <CheckCircle2 className="h-3.5 w-3.5" />
              {createMutation.isPending ? 'Saving...' : 'Create Booking'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
