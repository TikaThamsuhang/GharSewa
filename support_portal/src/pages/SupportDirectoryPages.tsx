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
  Wrench,
} from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { useAuth } from '../auth/AuthContext';
import { DataState, PageHeader, StatCard, StatusBadge } from '../components/ui';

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
    <div className="space-y-6">
      <PageHeader
        title="Customer Directory"
        subtitle="Customers with active or past service requests. Reach out cleanly via Phone or WhatsApp."
      />

      <div className="rounded-2xl border border-hairline bg-white p-4">
        <div className="relative max-w-md">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search customer name or phone number..."
            className="w-full rounded-xl border border-hairline bg-surface-soft/60 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none"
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
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {customers.map((c) => (
            <div key={c.phone + c.name} className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="font-display text-base font-bold text-hearth flex items-center gap-1.5">
                    <Users className="h-4 w-4 text-primary" /> {c.name}
                  </h3>
                  <p className="text-xs text-slate-500 tabular-nums mt-0.5">{c.phone}</p>
                </div>
                {c.activeBookings > 0 && (
                  <span className="rounded-full bg-amber-50 px-2.5 py-0.5 text-[11px] font-semibold text-amber-800">
                    {c.activeBookings} Active
                  </span>
                )}
              </div>
              <p className="text-xs text-slate-600">{c.city}</p>
              <p className="text-xs text-slate-500">
                Latest: <strong>{c.latestService}</strong> ({c.totalBookings} total request
                {c.totalBookings === 1 ? '' : 's'})
              </p>
              <div className="flex flex-wrap items-center justify-between gap-2 border-t border-hairline pt-3">
                <div className="flex gap-2">
                  <a
                    href={`tel:${c.phone}`}
                    className="inline-flex items-center gap-1 rounded-lg border border-hairline px-2.5 py-1.5 text-xs font-semibold text-hearth"
                  >
                    <Phone className="h-3.5 w-3.5 text-primary" /> Call
                  </a>
                  <a
                    href={formatWaLink(
                      c.phone,
                      `Namaste ${c.name}, GHARSEWA Support following up on your ${c.latestService} request.`,
                    )}
                    target="_blank"
                    rel="noreferrer"
                    className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white"
                  >
                    <MessageCircle className="h-3.5 w-3.5" /> WhatsApp
                  </a>
                </div>
                <Link
                  to={`/bookings/${c.latestBookingId}`}
                  className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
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
    <div className="space-y-6">
      <PageHeader
        title="Assigned Technicians"
        subtitle="Contact technicians currently coordinating jobs or inspect their active assignments. To match new pros, open a booking and use Eligible Verified Technicians."
      />

      <div className="rounded-2xl border border-hairline bg-white p-4">
        <div className="relative max-w-md">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search technician name or phone..."
            className="w-full rounded-xl border border-hairline bg-surface-soft/60 pl-9 pr-3 py-2 text-sm focus:border-primary focus:bg-white focus:outline-none"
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
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {technicians.map((t) => (
            <div key={t.phone + t.name} className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="font-display text-base font-bold text-hearth flex items-center gap-1.5">
                    <Wrench className="h-4 w-4 text-primary" /> {t.name}
                  </h3>
                  <p className="text-xs text-slate-500 tabular-nums mt-0.5">{t.phone}</p>
                </div>
                <span className="rounded-full bg-primary-soft px-2.5 py-0.5 text-[11px] font-semibold text-hearth">
                  {t.activeJobs} Active
                </span>
              </div>
              <p className="text-xs text-slate-500">
                Latest: <strong>{t.latestService}</strong> &bull; {t.completedJobs} completed
              </p>
              <div className="flex flex-wrap items-center justify-between gap-2 border-t border-hairline pt-3">
                {t.phone && (
                  <div className="flex gap-2">
                    <a
                      href={`tel:${t.phone}`}
                      className="inline-flex items-center gap-1 rounded-lg border border-hairline px-2.5 py-1.5 text-xs font-semibold text-hearth"
                    >
                      <Phone className="h-3.5 w-3.5 text-primary" /> Call
                    </a>
                    <a
                      href={formatWaLink(
                        t.phone,
                        `Namaste ${t.name}, GHARSEWA Support following up on your assigned job (${t.latestService}).`,
                      )}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-2.5 py-1.5 text-xs font-semibold text-white"
                    >
                      <MessageCircle className="h-3.5 w-3.5" /> WhatsApp
                    </a>
                  </div>
                )}
                <Link
                  to={`/bookings/${t.latestBookingId}`}
                  className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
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
    <div className="space-y-6">
      <PageHeader
        title="Notifications"
        subtitle="Real-time alerts for new service requests, technician replies, submitted Price Estimates, and completed work."
        action={
          unread > 0 ? (
            <button
              type="button"
              disabled={markAllMutation.isPending}
              onClick={() => markAllMutation.mutate()}
              className="inline-flex items-center gap-1.5 rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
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
        <div className="space-y-2.5">
          {items.map((n) => (
            <div
              key={n.id}
              className={`rounded-2xl border p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 ${
                n.is_read ? 'border-hairline bg-white' : 'border-primary/40 bg-primary-soft/35'
              }`}
            >
              <div className="space-y-1">
                <div className="flex flex-wrap items-center gap-2">
                  <Bell className={`h-4 w-4 ${n.is_read ? 'text-slate-400' : 'text-accent'}`} />
                  <h3 className="text-sm font-bold text-hearth">{n.title}</h3>
                  {!n.is_read && <StatusBadge status="ACTIVE" />}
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
                    className="rounded-xl bg-hearth hover:bg-primary px-3 py-1.5 text-xs font-semibold text-white"
                  >
                    Open Booking
                  </Link>
                )}
                {!n.is_read && (
                  <button
                    type="button"
                    onClick={() => markReadMutation.mutate(n.id)}
                    className="rounded-xl border border-hairline bg-white px-3 py-1.5 text-xs font-semibold text-hearth hover:bg-surface-soft cursor-pointer"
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
    <div className="space-y-6">
      <PageHeader
        title="Support Desk Settings"
        subtitle="View your Support officer account and active GHARSEWA platform contact lines. Platform-wide changes are managed by Admin."
      />

      <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
        <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
          <h3 className="font-display text-sm font-bold text-hearth flex items-center gap-1.5">
            <Users className="h-4 w-4 text-primary" /> Your Support Profile
          </h3>
          <div className="text-sm space-y-1.5 text-slate-700">
            <p>
              <strong>Name:</strong> {user?.full_name}
            </p>
            <p>
              <strong>Phone:</strong> <span className="tabular-nums">{user?.phone_number}</span>
            </p>
            <p>
              <strong>Role:</strong> Customer Support Officer
            </p>
          </div>
        </div>

        <div className="rounded-2xl border border-hairline bg-white p-5 space-y-3">
          <h3 className="font-display text-sm font-bold text-hearth flex items-center gap-1.5">
            <Settings className="h-4 w-4 text-primary" /> Official GHARSEWA Support Channels
          </h3>
          {cfg ? (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 pt-1">
              <StatCard label="Business Mode" value={cfg.active_business_model} accent="teal" />
              <StatCard label="Support Phone" value={cfg.support_phone} />
              <StatCard label="Support WhatsApp" value={cfg.support_whatsapp} />
              <StatCard label="Payout Day" value={cfg.payout_day_of_week || 'MONDAY'} />
            </div>
          ) : (
            <p className="text-xs text-slate-500">Loading platform settings...</p>
          )}
        </div>
      </div>
    </div>
  );
}
