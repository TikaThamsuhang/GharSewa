import { useMemo, useState, type FormEvent } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  ArrowRight,
  CalendarClock,
  CheckCircle2,
  Filter,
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
import { DataState, Modal, PageHeader, StatCard, StatusBadge } from '../components/ui';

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
    title: 'Customer Support Dashboard',
    subtitle: 'Monitor requests requiring action, coordinate with customers and technicians, and track daily work.',
  },
  REQUESTED: {
    title: 'New Service Requests',
    subtitle: 'Fresh requests submitted from Mobile App, Web, Phone, or WhatsApp awaiting initial review.',
  },
  UNCLAIMED: {
    title: 'Awaiting Customer Contact & Claim',
    subtitle: 'Unclaimed requests waiting for a Support officer to take ownership and reach out.',
  },
  ASSIGN_NEEDED: {
    title: 'Awaiting Technician Assignment',
    subtitle: 'Requests ready to assign or reassign to an eligible verified technician.',
  },
  TECHNICIAN_ASSIGNED: {
    title: 'Awaiting Technician Response',
    subtitle: 'Assigned jobs waiting for technician acceptance or decline confirmation.',
  },
  ESTIMATE_NEEDED: {
    title: 'Awaiting Price Estimate',
    subtitle: 'Accepted bookings or completed inspections ready for an itemised Price Estimate.',
  },
  AWAITING_CUSTOMER_APPROVAL: {
    title: 'Awaiting Customer Approval',
    subtitle: 'Price Estimates sent to customers awaiting approval in app or via WhatsApp/Phone.',
  },
  UPCOMING: {
    title: 'Upcoming Appointments & Inspections',
    subtitle: 'Confirmed bookings and scheduled on-site inspections.',
  },
  IN_PROGRESS: {
    title: 'Jobs Currently In Progress',
    subtitle: 'Active jobs where the technician is currently working.',
  },
  WORK_SUBMITTED: {
    title: 'Work Submitted for Review',
    subtitle: 'Jobs with submitted Before & After photos ready for customer review confirmation.',
  },
  AWAITING_PAYMENT: {
    title: 'Payment Pending',
    subtitle: 'Confirmed completed work awaiting customer online payment verification.',
  },
  DISPUTED: {
    title: 'Disputed Bookings',
    subtitle: 'Escalated bookings awaiting Admin review.',
  },
};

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
        text: `Booking ${shortRef(created.id)} created and added to the Support queue.`,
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

  const todaysAppointmentsCount = useMemo(() => {
    const today = new Date();
    return allBookings.filter(
      (b) =>
        isSameDay(b.scheduled_appointment_at || b.inspection_scheduled_at, today) &&
        !['COMPLETED', 'CANCELLED'].includes(b.status),
    ).length;
  }, [allBookings]);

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
      if (activeQueue === 'UNCLAIMED' && (b.assigned_support_id !== null || ['COMPLETED', 'CANCELLED'].includes(b.status))) {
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

      // 3. Search by booking ref, customer name, customer phone, problem, or service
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
    if (q === 'ALL') {
      setSearchParams({});
    } else {
      setSearchParams({ queue: q });
    }
  };

  const resetFilters = () => {
    setSearchText('');
    setStatusFilter('');
    setServiceFilter('');
    setTechFilter('');
    setDateFilter('ALL');
    setOwnershipFilter('ALL');
  };

  const handleCreate = (e: FormEvent) => {
    e.preventDefault();
    setFormError(null);
    const chosenServiceId = serviceId || services[0]?.id;
    if (!customerPhone.trim() || !firstName.trim() || !chosenServiceId || !streetAddress.trim()) {
      setFormError('Please fill in Customer Phone, First Name, Service, and Street Address.');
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
    <div className="space-y-6">
      <PageHeader
        title={meta.title}
        subtitle={meta.subtitle}
        action={
          <div className="flex flex-wrap items-center gap-2.5">
            <button
              type="button"
              onClick={() => {
                void bookingsQuery.refetch();
                void summaryQuery.refetch();
              }}
              className="inline-flex items-center gap-1.5 rounded-xl border border-hairline bg-white px-3.5 py-2.5 text-xs font-semibold text-hearth hover:bg-surface-soft transition cursor-pointer"
            >
              <RefreshCw className={`h-3.5 w-3.5 ${bookingsQuery.isFetching ? 'animate-spin' : ''}`} />
              Refresh Queue
            </button>
            <button
              type="button"
              onClick={() => {
                setFormError(null);
                setCreateOpen(true);
              }}
              className="inline-flex items-center gap-1.5 rounded-xl bg-accent hover:bg-amber-600 px-4 py-2.5 text-xs font-semibold text-white shadow-xs transition cursor-pointer"
            >
              <Plus className="h-4 w-4" />
              New Phone / WhatsApp Booking
            </button>
          </div>
        }
      />

      {toast && (
        <div
          className={`flex items-center justify-between gap-3 rounded-xl border px-4 py-3 text-sm ${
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

      {/* Actionable Operational Summary Cards */}
      {summary && (
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3.5">
          <button
            type="button"
            onClick={() => setQueue('REQUESTED')}
            className="text-left transition hover:-translate-y-0.5 cursor-pointer"
          >
            <StatCard
              label="New Requests"
              value={summary.requested}
              hint="Click to review queue"
              accent="amber"
            />
          </button>
          <button
            type="button"
            onClick={() => setQueue('ASSIGN_NEEDED')}
            className="text-left transition hover:-translate-y-0.5 cursor-pointer"
          >
            <StatCard
              label="Needs Attention"
              value={summary.technician_declined + (summary.unassigned_support ?? 0)}
              hint={`${summary.technician_declined} declined · ${summary.unassigned_support ?? 0} unclaimed`}
              accent={summary.technician_declined > 0 ? 'red' : 'teal'}
            />
          </button>
          <button
            type="button"
            onClick={() => setQueue('AWAITING_CUSTOMER_APPROVAL')}
            className="text-left transition hover:-translate-y-0.5 cursor-pointer"
          >
            <StatCard
              label="Customer Approval"
              value={summary.awaiting_customer_approval}
              hint={`${summary.technician_assigned} awaiting tech reply`}
              accent="teal"
            />
          </button>
          <button
            type="button"
            onClick={() => setQueue('UPCOMING')}
            className="text-left transition hover:-translate-y-0.5 cursor-pointer"
          >
            <StatCard
              label="Today's Appointments"
              value={todaysAppointmentsCount}
              hint={`${summary.in_progress} jobs in progress`}
            />
          </button>
          <button
            type="button"
            onClick={() => setQueue('WORK_SUBMITTED')}
            className="text-left transition hover:-translate-y-0.5 cursor-pointer"
          >
            <StatCard
              label="Work & Payment"
              value={summary.work_submitted + summary.awaiting_payment}
              hint={`${summary.work_submitted} to review · ${summary.awaiting_payment} pay pending`}
              accent={summary.open_complaints > 0 ? 'red' : false}
            />
          </button>
        </div>
      )}

      {/* Search & Multi-Facet Filters */}
      <div className="rounded-2xl border border-hairline bg-white p-4 space-y-3">
        <div className="grid grid-cols-1 md:grid-cols-12 gap-3">
          <div className="relative md:col-span-4">
            <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={searchText}
              onChange={(e) => setSearchText(e.target.value)}
              placeholder="Search booking #, customer name, phone, problem..."
              className="w-full rounded-xl border border-hairline bg-surface-soft/50 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/15"
            />
          </div>

          <div className="md:col-span-2">
            <select
              aria-label="Filter by status"
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="">All Statuses</option>
              <option value="REQUESTED">Requested</option>
              <option value="TECHNICIAN_ASSIGNED">Technician Assigned</option>
              <option value="TECHNICIAN_ACCEPTED">Technician Accepted</option>
              <option value="TECHNICIAN_DECLINED">Technician Declined</option>
              <option value="INSPECTION_SCHEDULED">Inspection Scheduled</option>
              <option value="INSPECTION_COMPLETED">Inspection Completed</option>
              <option value="ESTIMATE_RECEIVED">Estimate Received</option>
              <option value="AWAITING_CUSTOMER_APPROVAL">Awaiting Approval</option>
              <option value="CONFIRMED">Confirmed</option>
              <option value="IN_PROGRESS">In Progress</option>
              <option value="WORK_SUBMITTED">Work Submitted</option>
              <option value="AWAITING_PAYMENT">Awaiting Payment</option>
              <option value="ON_HOLD">On Hold</option>
              <option value="COMPLETED">Completed</option>
              <option value="DISPUTED">Disputed</option>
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

          <div className="md:col-span-2">
            <select
              aria-label="Filter by technician"
              value={techFilter}
              onChange={(e) => setTechFilter(e.target.value)}
              className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="">All Technicians</option>
              <option value="__UNASSIGNED__">Unassigned Only</option>
              {uniqueTechnicians.map((name) => (
                <option key={name} value={name}>
                  {name}
                </option>
              ))}
            </select>
          </div>

          <div className="md:col-span-2">
            <select
              aria-label="Filter by date"
              value={dateFilter}
              onChange={(e) => setDateFilter(e.target.value as 'ALL' | 'TODAY' | 'LAST_7_DAYS')}
              className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-xs font-medium text-hearth focus:border-primary focus:outline-none"
            >
              <option value="ALL">All Dates</option>
              <option value="TODAY">Created Today</option>
              <option value="LAST_7_DAYS">Last 7 Days</option>
            </select>
          </div>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2 pt-1 border-t border-hairline/70">
          <div className="flex flex-wrap items-center gap-2">
            <span className="inline-flex items-center gap-1 text-xs font-semibold text-slate-500">
              <Filter className="h-3.5 w-3.5" /> Ownership:
            </span>
            {(
              [
                ['ALL', 'All Queue'],
                ['MINE', `Assigned to Me (${summary?.my_assigned ?? 0})`],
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
              Showing {filteredBookings.length} booking{filteredBookings.length === 1 ? '' : 's'}
            </span>
            {(activeQueue !== 'ALL' ||
              searchText ||
              statusFilter ||
              serviceFilter ||
              techFilter ||
              dateFilter !== 'ALL' ||
              ownershipFilter !== 'ALL') && (
              <button
                type="button"
                onClick={() => {
                  resetFilters();
                  setQueue('ALL');
                }}
                className="font-semibold text-primary hover:underline cursor-pointer"
              >
                Clear All Filters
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
        emptyMessage="No bookings match the selected view or filters."
      >
        {/* Desktop Table */}
        <div className="hidden lg:block overflow-x-auto rounded-2xl border border-hairline bg-white">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-hairline bg-surface-soft/70 text-[11px] font-bold uppercase tracking-wider text-slate-500">
                <th className="py-3.5 px-4">Booking</th>
                <th className="py-3.5 px-4">Customer & Contact</th>
                <th className="py-3.5 px-4">Service & Problem</th>
                <th className="py-3.5 px-4">Technician</th>
                <th className="py-3.5 px-4">Status & Owner</th>
                <th className="py-3.5 px-4">Schedule</th>
                <th className="py-3.5 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-hairline text-sm">
              {filteredBookings.map((b) => {
                const isMine = b.assigned_support_id === user?.id;
                const needsUrgentAttention =
                  b.urgency === 'URGENT' || b.status === 'TECHNICIAN_DECLINED' || b.status === 'DISPUTED';
                return (
                  <tr
                    key={b.id}
                    className={`hover:bg-canvas/80 transition-colors ${
                      needsUrgentAttention ? 'bg-rose-50/35' : ''
                    }`}
                  >
                    <td className="py-3.5 px-4 align-top">
                      <Link
                        to={`/bookings/${b.id}`}
                        className="font-mono text-xs font-bold text-primary hover:underline"
                      >
                        {shortRef(b.id)}
                      </Link>
                      <div className="mt-1 flex flex-wrap gap-1">
                        <span className="rounded bg-surface-soft px-1.5 py-0.5 text-[10px] font-semibold text-slate-600">
                          {b.source_channel || 'APP'}
                        </span>
                        {b.urgency && b.urgency !== 'NORMAL' && (
                          <span
                            className={`rounded px-1.5 py-0.5 text-[10px] font-bold ${
                              b.urgency === 'URGENT' || b.urgency === 'HIGH'
                                ? 'bg-rose-100 text-rose-700'
                                : 'bg-slate-100 text-slate-600'
                            }`}
                          >
                            {b.urgency}
                          </span>
                        )}
                      </div>
                    </td>
                    <td className="py-3.5 px-4 align-top">
                      <div className="font-semibold text-hearth">{b.customer_name}</div>
                      <div className="text-xs text-slate-500 tabular-nums">{b.customer_phone}</div>
                      <div className="mt-1.5 flex items-center gap-2">
                        <a
                          href={`tel:${b.customer_phone}`}
                          className="inline-flex items-center gap-1 rounded-md border border-hairline px-2 py-0.5 text-[11px] font-semibold text-hearth hover:bg-surface-soft"
                        >
                          <Phone className="h-3 w-3 text-primary" /> Call
                        </a>
                        <a
                          href={formatWaLink(
                            b.customer_phone,
                            `Namaste ${b.customer_name}, GHARSEWA Support contacting you regarding Booking ${shortRef(b.id)} (${b.service_name}).`,
                          )}
                          target="_blank"
                          rel="noreferrer"
                          className="inline-flex items-center gap-1 rounded-md bg-emerald-50 border border-emerald-200 px-2 py-0.5 text-[11px] font-semibold text-emerald-700 hover:bg-emerald-100"
                        >
                          <MessageCircle className="h-3 w-3" /> WhatsApp
                        </a>
                      </div>
                    </td>
                    <td className="py-3.5 px-4 align-top max-w-xs">
                      <div className="font-semibold text-hearth">{b.service_name}</div>
                      <div className="text-xs text-slate-600 line-clamp-1">
                        {b.problem_name || b.description || 'General service request'}
                      </div>
                      <div className="text-[11px] text-slate-400 mt-0.5">
                        {b.booking_type === 'INSPECTION_FIRST' ? 'Inspection First' : 'Estimate Required'} ·{' '}
                        {b.address.city}
                        {b.address.ward_number ? `-${b.address.ward_number}` : ''}
                      </div>
                    </td>
                    <td className="py-3.5 px-4 align-top">
                      {b.technician_name ? (
                        <div>
                          <div className="font-medium text-hearth">{b.technician_name}</div>
                          {b.technician_phone && (
                            <div className="text-[11px] text-slate-500 tabular-nums">
                              {b.technician_phone}
                            </div>
                          )}
                        </div>
                      ) : (
                        <span className="inline-flex items-center rounded-full bg-amber-50 px-2 py-0.5 text-[11px] font-semibold text-amber-800">
                          Unassigned
                        </span>
                      )}
                    </td>
                    <td className="py-3.5 px-4 align-top">
                      <StatusBadge status={b.status} />
                      <div className="text-[11px] text-slate-500 mt-1">
                        {b.assigned_support_name
                          ? isMine
                            ? 'Owner: You'
                            : `Owner: ${b.assigned_support_name}`
                          : 'Unclaimed'}
                      </div>
                    </td>
                    <td className="py-3.5 px-4 align-top text-xs text-slate-600">
                      {b.scheduled_appointment_at ? (
                        <div className="inline-flex items-center gap-1 font-semibold text-primary">
                          <CalendarClock className="h-3.5 w-3.5 shrink-0" />
                          {new Date(b.scheduled_appointment_at).toLocaleString()}
                        </div>
                      ) : b.preferred_datetime ? (
                        <div>Pref: {new Date(b.preferred_datetime).toLocaleString()}</div>
                      ) : (
                        <span className="text-slate-400">Not scheduled</span>
                      )}
                    </td>
                    <td className="py-3.5 px-4 align-top text-right">
                      <div className="inline-flex items-center justify-end gap-2">
                        {!isMine && (
                          <button
                            type="button"
                            disabled={claimMutation.isPending}
                            onClick={() => claimMutation.mutate(b.id)}
                            className="inline-flex items-center gap-1 rounded-xl border border-hairline bg-white px-2.5 py-1.5 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
                          >
                            <UserCheck className="h-3.5 w-3.5" />
                            {b.assigned_support_id ? 'Take Over' : 'Claim'}
                          </button>
                        )}
                        <Link
                          to={`/bookings/${b.id}`}
                          className="inline-flex items-center gap-1 rounded-xl bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white transition-colors"
                        >
                          Manage <ArrowRight className="h-3.5 w-3.5" />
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
                <div className="space-y-1.5">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="font-mono text-xs font-bold text-primary">{shortRef(b.id)}</span>
                    <StatusBadge status={b.status} />
                  </div>
                  <h3 className="font-display text-base font-bold text-hearth">{b.service_name}</h3>
                  <p className="text-xs text-slate-600">
                    Customer: <strong>{b.customer_name}</strong> ({b.customer_phone})
                  </p>
                  <p className="text-xs text-slate-500">
                    Tech: {b.technician_name || 'Unassigned'} &bull; Owner:{' '}
                    {b.assigned_support_name || 'Unclaimed'}
                  </p>
                </div>

                <div className="flex flex-wrap items-center justify-between gap-2 border-t border-hairline pt-3">
                  <div className="flex items-center gap-2">
                    <a
                      href={`tel:${b.customer_phone}`}
                      className="inline-flex items-center gap-1 rounded-lg border border-hairline px-2.5 py-1.5 text-xs font-semibold text-hearth"
                    >
                      <Phone className="h-3.5 w-3.5 text-primary" /> Call
                    </a>
                    <a
                      href={formatWaLink(
                        b.customer_phone,
                        `Namaste ${b.customer_name}, GHARSEWA Support regarding Booking ${shortRef(b.id)}.`,
                      )}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white"
                    >
                      <MessageCircle className="h-3.5 w-3.5" /> WhatsApp
                    </a>
                  </div>
                  <div className="flex items-center gap-2">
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
                      Manage <ArrowRight className="h-3.5 w-3.5" />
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
        title="Register Customer Request (Phone / WhatsApp)"
        onClose={() => setCreateOpen(false)}
      >
        <form onSubmit={handleCreate} className="space-y-4">
          {formError && (
            <div className="rounded-xl border border-rose-200 bg-rose-50 px-3.5 py-2.5 text-xs text-rose-700">
              {formError}
            </div>
          )}

          {/* Group 1: Caller & Contact Channel */}
          <div className="rounded-xl border border-hairline bg-surface-soft/50 p-3.5 space-y-3">
            <p className="text-xs font-bold uppercase tracking-wider text-hearth">
              1. Customer & Contact Channel
            </p>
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
                  <option value="WHATSAPP">WhatsApp Enquiry</option>
                  <option value="PHONE">Phone Call</option>
                  <option value="SUPPORT_CREATED">Support Created</option>
                </select>
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Customer Phone *
                </label>
                <input
                  required
                  placeholder="98XXXXXXXX or +97798XXXXXXXX"
                  value={customerPhone}
                  onChange={(e) => setCustomerPhone(e.target.value)}
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                />
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">First Name *</label>
                <input
                  required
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
              2. Service & Problem Details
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
                <label className="block text-xs font-semibold text-slate-600 mb-1">Booking Type</label>
                <select
                  value={bookingType}
                  onChange={(e) =>
                    setBookingType(e.target.value as 'QUOTE_REQUIRED' | 'INSPECTION_FIRST')
                  }
                  className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
                >
                  <option value="QUOTE_REQUIRED">Estimate First (Recommended)</option>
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
                Full Description / Customer Notes (Optional)
              </label>
              <textarea
                rows={2}
                placeholder="Share what the customer explained on phone/WhatsApp..."
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
              />
            </div>
          </div>

          {/* Group 3: Service Location */}
          <div className="rounded-xl border border-hairline bg-surface-soft/50 p-3.5 space-y-3">
            <p className="text-xs font-bold uppercase tracking-wider text-hearth">
              3. Service Address (Ghorahi, Dang)
            </p>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <div className="sm:col-span-2">
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Street / Tole Address *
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
                <label className="block text-xs font-semibold text-slate-600 mb-1">Ward (Optional)</label>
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
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Nearby Landmark / Call Note (Optional)
              </label>
              <input
                placeholder="e.g. Opposite Siddhartha Bank; customer home after 2 PM"
                value={landmark}
                onChange={(e) => {
                  setLandmark(e.target.value);
                  setNotes(e.target.value);
                }}
                className="w-full rounded-xl border border-hairline bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
              />
            </div>
          </div>

          <div className="flex justify-end gap-2.5 pt-1">
            <button
              type="button"
              onClick={() => setCreateOpen(false)}
              className="rounded-xl border border-hairline px-4 py-2.5 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={createMutation.isPending}
              className="inline-flex items-center gap-1.5 rounded-xl bg-hearth hover:bg-primary px-5 py-2.5 text-xs font-semibold text-white cursor-pointer disabled:opacity-60"
            >
              <CheckCircle2 className="h-3.5 w-3.5" />
              {createMutation.isPending ? 'Creating Booking...' : 'Save & Open in Queue'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
