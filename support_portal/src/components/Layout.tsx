import { useState, type ComponentType } from 'react';
import { Link, Outlet, useLocation } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import {
  Bell,
  CalendarClock,
  CheckCircle2,
  ClipboardCheck,
  ClipboardList,
  Clock,
  CreditCard,
  FileSpreadsheet,
  Inbox,
  LayoutDashboard,
  LogOut,
  Menu,
  MessageSquareWarning,
  PhoneCall,
  Settings,
  UserCheck,
  Users,
  Wrench,
  X,
} from 'lucide-react';
import { useAuth } from '../auth/AuthContext';
import { adminApi } from '../api/adminApi';
import { BrandLogo } from './BrandLogo';

interface NavEntry {
  to: string;
  label: string;
  icon: ComponentType<{ className?: string }>;
  queueKey?: string;
  badgeKey?:
    | 'requested'
    | 'unassigned_support'
    | 'technician_declined'
    | 'technician_assigned'
    | 'estimate_received'
    | 'awaiting_customer_approval'
    | 'in_progress'
    | 'work_submitted'
    | 'awaiting_payment'
    | 'open_complaints'
    | 'unread_notifications';
}

const OVERVIEW_NAV: NavEntry[] = [
  { to: '/', label: 'Dashboard', icon: LayoutDashboard, queueKey: 'ALL' },
];

const BOOKING_NAV: NavEntry[] = [
  { to: '/?queue=REQUESTED', label: 'New Requests', icon: Inbox, queueKey: 'REQUESTED', badgeKey: 'requested' },
  {
    to: '/?queue=UNCLAIMED',
    label: 'Awaiting Contact',
    icon: PhoneCall,
    queueKey: 'UNCLAIMED',
    badgeKey: 'unassigned_support',
  },
  {
    to: '/?queue=ASSIGN_NEEDED',
    label: 'Needs Tech Assignment',
    icon: UserCheck,
    queueKey: 'ASSIGN_NEEDED',
  },
  {
    to: '/?queue=TECHNICIAN_ASSIGNED',
    label: 'Awaiting Tech Response',
    icon: Clock,
    queueKey: 'TECHNICIAN_ASSIGNED',
    badgeKey: 'technician_assigned',
  },
  {
    to: '/?queue=ESTIMATE_NEEDED',
    label: 'Awaiting Price Estimate',
    icon: FileSpreadsheet,
    queueKey: 'ESTIMATE_NEEDED',
    badgeKey: 'estimate_received',
  },
  {
    to: '/?queue=AWAITING_CUSTOMER_APPROVAL',
    label: 'Customer Approval',
    icon: ClipboardCheck,
    queueKey: 'AWAITING_CUSTOMER_APPROVAL',
    badgeKey: 'awaiting_customer_approval',
  },
  { to: '/?queue=UPCOMING', label: 'Upcoming Appointments', icon: CalendarClock, queueKey: 'UPCOMING' },
  { to: '/?queue=IN_PROGRESS', label: 'Jobs In Progress', icon: Wrench, queueKey: 'IN_PROGRESS', badgeKey: 'in_progress' },
  {
    to: '/?queue=WORK_SUBMITTED',
    label: 'Work Submitted',
    icon: CheckCircle2,
    queueKey: 'WORK_SUBMITTED',
    badgeKey: 'work_submitted',
  },
  {
    to: '/?queue=AWAITING_PAYMENT',
    label: 'Payment Pending',
    icon: CreditCard,
    queueKey: 'AWAITING_PAYMENT',
    badgeKey: 'awaiting_payment',
  },
  {
    to: '/complaints',
    label: 'Complaints & Disputes',
    icon: MessageSquareWarning,
    badgeKey: 'open_complaints',
  },
];

const DIRECTORY_NAV: NavEntry[] = [
  { to: '/customers', label: 'Customers', icon: Users },
  { to: '/technicians', label: 'Technicians', icon: ClipboardList },
  { to: '/notifications', label: 'Notifications', icon: Bell, badgeKey: 'unread_notifications' },
  { to: '/settings', label: 'Settings', icon: Settings },
];

export function Layout() {
  const { user, logout } = useAuth();
  const [mobileOpen, setMobileOpen] = useState(false);
  const location = useLocation();
  const searchParams = new URLSearchParams(location.search);
  const currentQueue = searchParams.get('queue') || 'ALL';

  const summaryQuery = useQuery({
    queryKey: ['support-dashboard'],
    queryFn: adminApi.getSupportDashboard,
    refetchInterval: 45000,
  });

  const notificationsQuery = useQuery({
    queryKey: ['support-notifications'],
    queryFn: adminApi.getNotifications,
    refetchInterval: 45000,
  });

  const unreadNotifications = (notificationsQuery.data ?? []).filter((n) => !n.is_read).length;

  const badgeCountFor = (key?: NavEntry['badgeKey']): number => {
    if (!key) return 0;
    if (key === 'unread_notifications') return unreadNotifications;
    const data = summaryQuery.data;
    if (!data) return 0;
    return Number(data[key] ?? 0);
  };

  const isActiveEntry = (entry: NavEntry) => {
    if (entry.to === '/') {
      return location.pathname === '/' && currentQueue === 'ALL';
    }
    if (entry.queueKey) {
      return location.pathname === '/' && currentQueue === entry.queueKey;
    }
    return location.pathname.startsWith(entry.to);
  };

  const renderSection = (title: string, items: NavEntry[]) => (
    <div className="mb-5">
      <p className="px-3 mb-1.5 text-[10px] font-bold uppercase tracking-[0.12em] text-white/45">
        {title}
      </p>
      <div className="space-y-0.5">
        {items.map((item) => {
          const Icon = item.icon;
          const active = isActiveEntry(item);
          const count = badgeCountFor(item.badgeKey);
          return (
            <Link
              key={item.to}
              to={item.to}
              onClick={() => setMobileOpen(false)}
              className={`flex items-center justify-between gap-2 rounded-xl px-3 py-2 text-[13px] font-medium transition-colors focus:outline-none focus:ring-2 focus:ring-accent/60 ${
                active
                  ? 'bg-primary text-white shadow-xs'
                  : 'text-white/80 hover:bg-white/10 hover:text-white'
              }`}
            >
              <span className="flex items-center gap-2.5 min-w-0">
                <Icon className={`h-4 w-4 shrink-0 ${active ? 'text-accent' : 'text-white/65'}`} />
                <span className="truncate">{item.label}</span>
              </span>
              {count > 0 && (
                <span
                  className={`rounded-full px-1.5 py-0.5 text-[10px] font-bold tabular-nums ${
                    active ? 'bg-accent text-white' : 'bg-white/15 text-white'
                  }`}
                >
                  {count}
                </span>
              )}
            </Link>
          );
        })}
      </div>
    </div>
  );

  const navContent = (
    <div className="flex h-full flex-col bg-hearth text-white">
      <div className="border-b border-white/10 px-5 py-4">
        <BrandLogo variant="inverted" subtitle="Customer Support" />
      </div>

      <nav className="flex-1 overflow-y-auto px-3 py-4" aria-label="Support Navigation">
        {renderSection('Overview', OVERVIEW_NAV)}
        {renderSection('Booking Management', BOOKING_NAV)}
        {renderSection('People & Workspace', DIRECTORY_NAV)}
      </nav>

      <div className="border-t border-white/10 p-4">
        <div className="mb-3 rounded-xl bg-white/10 px-3 py-2.5">
          <div className="text-xs font-semibold text-white truncate">
            {user?.full_name || 'Support Officer'}
          </div>
          <div className="text-[11px] text-white/70 tabular-nums">{user?.phone_number}</div>
          <div className="mt-1 inline-flex items-center gap-1 rounded-full bg-accent/20 px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-accent">
            Customer Support
          </div>
        </div>
        <button
          type="button"
          onClick={() => void logout()}
          className="flex w-full items-center justify-center gap-2 rounded-xl border border-white/20 px-3 py-2 text-xs font-semibold text-white/90 hover:bg-white/10 transition cursor-pointer"
        >
          <LogOut className="h-3.5 w-3.5" />
          Sign Out
        </button>
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen bg-canvas">
      <aside className="hidden w-68 shrink-0 lg:block sticky top-0 h-screen">{navContent}</aside>

      {mobileOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="w-72 shrink-0">{navContent}</div>
          <div
            className="flex-1 bg-slate-950/50 backdrop-blur-xs"
            onClick={() => setMobileOpen(false)}
          />
        </div>
      )}

      <div className="flex flex-1 flex-col min-w-0">
        <header className="sticky top-0 z-30 flex items-center justify-between border-b border-hairline bg-white px-4 py-3 lg:hidden">
          <div className="flex items-center gap-2.5">
            <button
              type="button"
              onClick={() => setMobileOpen(!mobileOpen)}
              className="rounded-lg p-1.5 text-hearth hover:bg-surface-soft cursor-pointer"
              aria-label="Toggle navigation menu"
            >
              {mobileOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
            </button>
            <BrandLogo subtitle="Customer Support" />
          </div>
          <Link
            to="/notifications"
            className="relative rounded-lg p-2 text-hearth hover:bg-surface-soft"
            aria-label="Notifications"
          >
            <Bell className="h-5 w-5" />
            {unreadNotifications > 0 && (
              <span className="absolute right-1 top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-accent px-1 text-[10px] font-bold text-white">
                {unreadNotifications}
              </span>
            )}
          </Link>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8 max-w-7xl w-full mx-auto">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
