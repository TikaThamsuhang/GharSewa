import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  ArrowRight,
  Bell,
  CheckCheck,
  MessageCircle,
  Phone,
  Search,
  Settings,
  Users,
} from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { useAuth } from '../auth/AuthContext';
import { DataState, PageHeader } from '../components/ui';

function formatWaLink(phone: string, text: string): string {
  const digits = phone.replace(/[^\d]/g, '');
  const full = digits.startsWith('977') ? digits : `977${digits.replace(/^0+/, '')}`;
  return `https://wa.me/${full}?text=${encodeURIComponent(text)}`;
}

export function SupportCustomersPage() {
  const [search, setSearch] = useState('');
  const bookingsQuery = useQuery({
    queryKey: ['support-bookings', 'ALL'],
    queryFn: () => adminApi.getBookings(),
  });

  const customers = useMemo(() => {
    const map = new Map<
      string,
      {
        name: string;
        phone: string;
        totalBookings: number;
        activeBookings: number;
        latestBookingId: string;
        latestService: string;
        city: string;
      }
    >();
    for (const b of bookingsQuery.data ?? []) {
      const key = b.customer_phone || b.customer_name;
      const existing = map.get(key);
      const isActive = !['COMPLETED', 'CANCELLED', 'REJECTED'].includes(b.status);
      if (!existing) {
        map.set(key, {
          name: b.customer_name,
          phone: b.customer_phone,
          totalBookings: 1,
          activeBookings: isActive ? 1 : 0,
          latestBookingId: b.id,
          latestService: b.service_name,
          city: `${b.address.street_address}, ${b.address.city}`,
        });
      } else {
        existing.totalBookings += 1;
        if (isActive) existing.activeBookings += 1;
      }
    }
    const q = search.trim().toLowerCase();
    return Array.from(map.values()).filter(
      (c) => !q || c.name.toLowerCase().includes(q) || c.phone.toLowerCase().includes(q),
    );
  }, [bookingsQuery.data, search]);

  return (
    <div className="space-y-5">
      <PageHeader
        title="Customers"
        subtitle="Customers from active and past bookings. Contact them directly via Phone or WhatsApp."
      />

      <div className="rounded-2xl border border-hairline bg-white p-4">
        <div className="relative max-w-md">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search by customer name or phone..."
            className="w-full rounded-xl border border-hairline bg-surface-soft/50 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/15"
          />
        </div>
      </div>

      <DataState
        isLoading={bookingsQuery.isLoading}
        isError={bookingsQuery.isError}
        error={bookingsQuery.error}
        isEmpty={customers.length === 0}
        emptyMessage="No customers found."
      >
        {/* Desktop Table */}
        <div className="hidden md:block overflow-x-auto rounded-2xl border border-hairline bg-white">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-hairline bg-surface-soft/70 text-[11px] font-bold uppercase tracking-wider text-slate-500">
                <th className="py-3 px-4">Customer</th>
                <th className="py-3 px-4">Location</th>
                <th className="py-3 px-4">Latest Service</th>
                <th className="py-3 px-4">Bookings</th>
                <th className="py-3 px-4 text-right">Contact &amp; Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-hairline text-sm">
              {customers.map((c) => (
                <tr key={c.phone + c.name} className="hover:bg-canvas/80 transition-colors">
                  <td className="py-3 px-4">
                    <div className="font-semibold text-hearth">{c.name}</div>
                    <div className="text-xs text-slate-500 tabular-nums">{c.phone}</div>
                  </td>
                  <td className="py-3 px-4 text-xs text-slate-600">{c.city}</td>
                  <td className="py-3 px-4 text-xs font-medium text-hearth">{c.latestService}</td>
                  <td className="py-3 px-4 text-xs whitespace-nowrap">
                    <span className="tabular-nums text-slate-700">{c.totalBookings} total</span>
                    {c.activeBookings > 0 && (
                      <span className="ml-2 rounded-full bg-amber-50 px-2 py-0.5 text-[10px] font-semibold text-amber-800 ring-1 ring-inset ring-amber-200">
                        {c.activeBookings} Active
                      </span>
                    )}
                  </td>
                  <td className="py-3 px-4 text-right whitespace-nowrap">
                    <div className="inline-flex items-center gap-1.5">
                      <a
                        href={`tel:${c.phone}`}
                        title={`Call ${c.name}`}
                        aria-label={`Call ${c.name}`}
                        className="rounded-lg border border-hairline p-1.5 text-hearth hover:bg-surface-soft"
                      >
                        <Phone className="h-3.5 w-3.5 text-primary" />
                      </a>
                      <a
                        href={formatWaLink(
                          c.phone,
                          `Namaste ${c.name}, GHARSEWA Support following up on your ${c.latestService} request.`,
                        )}
                        target="_blank"
                        rel="noreferrer"
                        title={`WhatsApp ${c.name}`}
                        aria-label={`WhatsApp ${c.name}`}
                        className="rounded-lg bg-emerald-50 border border-emerald-200 p-1.5 text-emerald-700 hover:bg-emerald-100"
                      >
                        <MessageCircle className="h-3.5 w-3.5" />
                      </a>
                      <Link
                        to={`/bookings/${c.latestBookingId}`}
                        className="inline-flex items-center gap-1 rounded-lg bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white transition-colors"
                      >
                        Latest <ArrowRight className="h-3 w-3" />
                      </Link>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {/* Mobile Cards */}
        <div className="grid grid-cols-1 gap-3 md:hidden">
          {customers.map((c) => (
            <div
              key={c.phone + c.name}
              className="rounded-2xl border border-hairline bg-white p-4 space-y-2.5"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="font-display text-base font-bold text-hearth">{c.name}</h3>
                  <p className="text-xs text-slate-500 tabular-nums">{c.phone}</p>
                </div>
                {c.activeBookings > 0 && (
                  <span className="rounded-full bg-amber-50 px-2 py-0.5 text-[10px] font-semibold text-amber-800 ring-1 ring-inset ring-amber-200">
                    {c.activeBookings} Active
                  </span>
                )}
              </div>
              <p className="text-xs text-slate-600">{c.city}</p>
              <p className="text-xs text-slate-500">
                Latest: <strong>{c.latestService}</strong> ({c.totalBookings} total)
              </p>
              <div className="flex items-center justify-between gap-2 border-t border-hairline pt-2.5">
                <div className="flex gap-1.5">
                  <a
                    href={`tel:${c.phone}`}
                    aria-label={`Call ${c.name}`}
                    className="rounded-lg border border-hairline p-2 text-hearth"
                  >
                    <Phone className="h-3.5 w-3.5 text-primary" />
                  </a>
                  <a
                    href={formatWaLink(
                      c.phone,
                      `Namaste ${c.name}, GHARSEWA Support following up on your ${c.latestService} request.`,
                    )}
                    target="_blank"
                    rel="noreferrer"
                    aria-label={`WhatsApp ${c.name}`}
                    className="rounded-lg bg-emerald-600 p-2 text-white"
                  >
                    <MessageCircle className="h-3.5 w-3.5" />
                  </a>
                </div>
                <Link
                  to={`/bookings/${c.latestBookingId}`}
                  className="inline-flex items-center gap-1 rounded-lg bg-hearth px-3 py-1.5 text-xs font-semibold text-white"
                >
                  Latest Booking <ArrowRight className="h-3 w-3" />
                </Link>
              </div>
            </div>
          ))}
        </div>
      </DataState>
    </div>
  );
}

export function SupportTechniciansPage() {
  const [search, setSearch] = useState('');
  const bookingsQuery = useQuery({
    queryKey: ['support-bookings', 'ALL'],
    queryFn: () => adminApi.getBookings(),
  });

  const technicians = useMemo(() => {
    const map = new Map<
      string,
      {
        name: string;
        phone: string;
        activeJobs: number;
        completedJobs: number;
        latestBookingId: string;
        latestService: string;
      }
    >();
    for (const b of bookingsQuery.data ?? []) {
      if (!b.technician_name) continue;
      const key = b.technician_phone || b.technician_name;
      const existing = map.get(key);
      const isCompleted = b.status === 'COMPLETED';
      const isCancelled = ['CANCELLED', 'REJECTED', 'TECHNICIAN_DECLINED'].includes(b.status);
      if (!existing) {
        map.set(key, {
          name: b.technician_name,
          phone: b.technician_phone ?? '',
          activeJobs: !isCompleted && !isCancelled ? 1 : 0,
          completedJobs: isCompleted ? 1 : 0,
          latestBookingId: b.id,
          latestService: b.service_name,
        });
      } else {
        if (isCompleted) existing.completedJobs += 1;
        else if (!isCancelled) existing.activeJobs += 1;
      }
    }
    const q = search.trim().toLowerCase();
    return Array.from(map.values()).filter(
      (t) => !q || t.name.toLowerCase().includes(q) || t.phone.toLowerCase().includes(q),
    );
  }, [bookingsQuery.data, search]);

  return (
    <div className="space-y-5">
      <PageHeader
        title="Assigned Technicians"
        subtitle="Technicians from active and past bookings. To match a new technician, open a booking and use Verified Technicians."
      />

      <div className="rounded-2xl border border-hairline bg-white p-4">
        <div className="relative max-w-md">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search by technician name or phone..."
            className="w-full rounded-xl border border-hairline bg-surface-soft/50 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/15"
          />
        </div>
      </div>

      <DataState
        isLoading={bookingsQuery.isLoading}
        isError={bookingsQuery.isError}
        error={bookingsQuery.error}
        isEmpty={technicians.length === 0}
        emptyMessage="No assigned technicians found yet."
      >
        {/* Desktop Table */}
        <div className="hidden md:block overflow-x-auto rounded-2xl border border-hairline bg-white">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-hairline bg-surface-soft/70 text-[11px] font-bold uppercase tracking-wider text-slate-500">
                <th className="py-3 px-4">Technician</th>
                <th className="py-3 px-4">Latest Service</th>
                <th className="py-3 px-4">Jobs</th>
                <th className="py-3 px-4 text-right">Contact &amp; Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-hairline text-sm">
              {technicians.map((t) => (
                <tr key={t.phone + t.name} className="hover:bg-canvas/80 transition-colors">
                  <td className="py-3 px-4">
                    <div className="font-semibold text-hearth">{t.name}</div>
                    <div className="text-xs text-slate-500 tabular-nums">{t.phone}</div>
                  </td>
                  <td className="py-3 px-4 text-xs font-medium text-hearth">{t.latestService}</td>
                  <td className="py-3 px-4 text-xs whitespace-nowrap">
                    <span className="rounded-full bg-primary-soft px-2 py-0.5 text-[10px] font-semibold text-hearth">
                      {t.activeJobs} Active
                    </span>
                    <span className="ml-2 text-slate-500 tabular-nums">
                      {t.completedJobs} completed
                    </span>
                  </td>
                  <td className="py-3 px-4 text-right whitespace-nowrap">
                    <div className="inline-flex items-center gap-1.5">
                      {t.phone && (
                        <>
                          <a
                            href={`tel:${t.phone}`}
                            title={`Call ${t.name}`}
                            aria-label={`Call ${t.name}`}
                            className="rounded-lg border border-hairline p-1.5 text-hearth hover:bg-surface-soft"
                          >
                            <Phone className="h-3.5 w-3.5 text-primary" />
                          </a>
                          <a
                            href={formatWaLink(
                              t.phone,
                              `Namaste ${t.name}, GHARSEWA Support following up on your assigned job (${t.latestService}).`,
                            )}
                            target="_blank"
                            rel="noreferrer"
                            title={`WhatsApp ${t.name}`}
                            aria-label={`WhatsApp ${t.name}`}
                            className="rounded-lg bg-emerald-50 border border-emerald-200 p-1.5 text-emerald-700 hover:bg-emerald-100"
                          >
                            <MessageCircle className="h-3.5 w-3.5" />
                          </a>
                        </>
                      )}
                      <Link
                        to={`/bookings/${t.latestBookingId}`}
                        className="inline-flex items-center gap-1 rounded-lg bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white transition-colors"
                      >
                        Open Job <ArrowRight className="h-3 w-3" />
                      </Link>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {/* Mobile Cards */}
        <div className="grid grid-cols-1 gap-3 md:hidden">
          {technicians.map((t) => (
            <div
              key={t.phone + t.name}
              className="rounded-2xl border border-hairline bg-white p-4 space-y-2.5"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="font-display text-base font-bold text-hearth">{t.name}</h3>
                  <p className="text-xs text-slate-500 tabular-nums">{t.phone}</p>
                </div>
                <span className="rounded-full bg-primary-soft px-2 py-0.5 text-[10px] font-semibold text-hearth">
                  {t.activeJobs} Active
                </span>
              </div>
              <p className="text-xs text-slate-500">
                Latest: <strong>{t.latestService}</strong> · {t.completedJobs} completed
              </p>
              <div className="flex items-center justify-between gap-2 border-t border-hairline pt-2.5">
                {t.phone ? (
                  <div className="flex gap-1.5">
                    <a
                      href={`tel:${t.phone}`}
                      aria-label={`Call ${t.name}`}
                      className="rounded-lg border border-hairline p-2 text-hearth"
                    >
                      <Phone className="h-3.5 w-3.5 text-primary" />
                    </a>
                    <a
                      href={formatWaLink(
                        t.phone,
                        `Namaste ${t.name}, GHARSEWA Support following up on your assigned job (${t.latestService}).`,
                      )}
                      target="_blank"
                      rel="noreferrer"
                      aria-label={`WhatsApp ${t.name}`}
                      className="rounded-lg bg-emerald-600 p-2 text-white"
                    >
                      <MessageCircle className="h-3.5 w-3.5" />
                    </a>
                  </div>
                ) : (
                  <span />
                )}
                <Link
                  to={`/bookings/${t.latestBookingId}`}
                  className="inline-flex items-center gap-1 rounded-lg bg-hearth px-3 py-1.5 text-xs font-semibold text-white"
                >
                  Open Job <ArrowRight className="h-3 w-3" />
                </Link>
              </div>
            </div>
          ))}
        </div>
      </DataState>
    </div>
  );
}

export function SupportNotificationsPage() {
  const queryClient = useQueryClient();
  const notificationsQuery = useQuery({
    queryKey: ['support-notifications'],
    queryFn: adminApi.getNotifications,
  });

  const markReadMutation = useMutation({
    mutationFn: (id: string) => adminApi.markNotificationRead(id),
    onSuccess: () => void queryClient.invalidateQueries({ queryKey: ['support-notifications'] }),
  });

  const markAllMutation = useMutation({
    mutationFn: () => adminApi.markAllNotificationsRead(),
    onSuccess: () => void queryClient.invalidateQueries({ queryKey: ['support-notifications'] }),
  });

  const items = notificationsQuery.data ?? [];
  const unread = items.filter((n) => !n.is_read).length;

  return (
    <div className="space-y-5">
      <PageHeader
        title="Notifications"
        subtitle="Updates for new service requests, technician replies, Price Estimates, and completed jobs."
        action={
          unread > 0 ? (
            <button
              type="button"
              disabled={markAllMutation.isPending}
              onClick={() => markAllMutation.mutate()}
              className="inline-flex items-center gap-1.5 rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer disabled:opacity-60"
            >
              <CheckCheck className="h-3.5 w-3.5" /> Mark All Read ({unread})
            </button>
          ) : undefined
        }
      />

      <DataState
        isLoading={notificationsQuery.isLoading}
        isError={notificationsQuery.isError}
        error={notificationsQuery.error}
        isEmpty={items.length === 0}
        emptyMessage="No notifications yet."
      >
        <div className="divide-y divide-hairline rounded-2xl border border-hairline bg-white overflow-hidden">
          {items.map((n) => (
            <div
              key={n.id}
              className={`p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 transition-colors ${
                n.is_read ? 'bg-white' : 'bg-accent-soft/40 border-l-4 border-l-accent'
              }`}
            >
              <div className="space-y-1 min-w-0">
                <div className="flex flex-wrap items-center gap-2">
                  <Bell
                    className={`h-4 w-4 shrink-0 ${n.is_read ? 'text-slate-400' : 'text-accent'}`}
                  />
                  <h2 className="text-sm font-bold text-hearth">{n.title}</h2>
                  {!n.is_read && (
                    <span className="rounded-full bg-accent/15 px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider text-accent">
                      New
                    </span>
                  )}
                </div>
                <p className="text-xs text-slate-700">{n.body}</p>
                <p className="text-[11px] text-slate-400">
                  {new Date(n.created_at).toLocaleString()}
                </p>
              </div>
              <div className="flex items-center gap-2 shrink-0">
                {n.reference_type === 'BOOKING' && n.reference_id && (
                  <Link
                    to={`/bookings/${n.reference_id}`}
                    className="rounded-lg bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white transition-colors"
                  >
                    Open Booking
                  </Link>
                )}
                {!n.is_read && (
                  <button
                    type="button"
                    onClick={() => markReadMutation.mutate(n.id)}
                    className="rounded-lg border border-hairline bg-white px-3 py-1.5 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
                  >
                    Mark Read
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      </DataState>
    </div>
  );
}

export function SupportSettingsPage() {
  const { user } = useAuth();
  const configQuery = useQuery({
    queryKey: ['support-public-config'],
    queryFn: adminApi.getPublicConfig,
  });
  const cfg = configQuery.data;

  return (
    <div className="space-y-5">
      <PageHeader
        title="Settings"
        subtitle="Your Support account details and official GHARSEWA contact lines. Platform settings are managed by Admin."
      />

      <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
        <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
          <h2 className="font-display text-sm font-bold text-hearth flex items-center gap-1.5">
            <Users className="h-4 w-4 text-primary" /> Your Account
          </h2>
          <dl className="divide-y divide-hairline text-sm">
            <div className="flex justify-between gap-4 py-2.5">
              <dt className="text-slate-500">Name</dt>
              <dd className="font-semibold text-hearth text-right">{user?.full_name || '—'}</dd>
            </div>
            <div className="flex justify-between gap-4 py-2.5">
              <dt className="text-slate-500">Phone</dt>
              <dd className="font-semibold text-hearth tabular-nums text-right">
                {user?.phone_number || '—'}
              </dd>
            </div>
            <div className="flex justify-between gap-4 py-2.5">
              <dt className="text-slate-500">Role</dt>
              <dd className="font-semibold text-hearth text-right">Customer Support</dd>
            </div>
          </dl>
        </div>

        <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
          <h2 className="font-display text-sm font-bold text-hearth flex items-center gap-1.5">
            <Settings className="h-4 w-4 text-primary" /> Official Support Channels
          </h2>
          {cfg ? (
            <dl className="divide-y divide-hairline text-sm">
              <div className="flex justify-between gap-4 py-2.5">
                <dt className="text-slate-500">Business Mode</dt>
                <dd className="font-semibold text-primary text-right">
                  {cfg.active_business_model}
                </dd>
              </div>
              <div className="flex justify-between gap-4 py-2.5">
                <dt className="text-slate-500">Support Phone</dt>
                <dd className="font-semibold text-hearth tabular-nums text-right">
                  {cfg.support_phone}
                </dd>
              </div>
              <div className="flex justify-between gap-4 py-2.5">
                <dt className="text-slate-500">Support WhatsApp</dt>
                <dd className="font-semibold text-hearth tabular-nums text-right">
                  {cfg.support_whatsapp}
                </dd>
              </div>
              <div className="flex justify-between gap-4 py-2.5">
                <dt className="text-slate-500">Technician Payout Day</dt>
                <dd className="font-semibold text-hearth text-right">
                  {cfg.payout_day_of_week || 'MONDAY'}
                </dd>
              </div>
            </dl>
          ) : (
            <p className="text-xs text-slate-500">Loading platform settings...</p>
          )}
        </div>
      </div>
    </div>
  );
}
