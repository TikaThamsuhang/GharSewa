import { useState } from 'react';
import { NavLink, Outlet } from 'react-router-dom';
import {
  LayoutDashboard,
  ShieldCheck,
  CalendarCheck,
  Wrench,
  Users,
  MessageSquareWarning,
  Receipt,
  FileSearch,
  Headphones,
  LogOut,
  Menu,
  Settings,
  X,
} from 'lucide-react';
import { useAuth } from '../auth/AuthContext';
import { BrandLogo } from './BrandLogo';

const adminNavItems = [
  { to: '/', label: 'Overview', icon: LayoutDashboard, end: true },
  { to: '/support', label: 'Support Queue', icon: Headphones },
  { to: '/bookings', label: 'Bookings & Disputes', icon: CalendarCheck },
  { to: '/technicians', label: 'Technicians', icon: ShieldCheck },
  { to: '/catalog', label: 'Service Catalog', icon: Wrench },
  { to: '/users', label: 'Users & Support', icon: Users },
  { to: '/complaints', label: 'Complaints', icon: MessageSquareWarning },
  { to: '/financials', label: 'Financials & Payouts', icon: Receipt },
  { to: '/settings', label: 'Platform Settings', icon: Settings },
  { to: '/audit', label: 'Reviews & Audit Logs', icon: FileSearch },
];

const supportNavItems = [
  { to: '/support', label: 'Support Queue', icon: Headphones, end: true },
  { to: '/complaints', label: 'Complaints', icon: MessageSquareWarning },
];

export function Layout() {
  const { user, logout } = useAuth();
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const isAdmin = user?.role === 'ADMIN';
  const navItems = isAdmin ? adminNavItems : supportNavItems;
  const portalSubtitle = isAdmin ? 'Admin Operations' : 'Customer Support Desk';

  const sidebarContent = (
    <div className="flex h-full flex-col bg-hearth text-white">
      <div className="flex items-center justify-between px-5 py-5 border-b border-white/10">
        <BrandLogo variant="inverted" subtitle={portalSubtitle} />
        <button
          type="button"
          onClick={() => setMobileNavOpen(false)}
          aria-label="Close navigation menu"
          className="lg:hidden rounded-lg p-1.5 text-white/75 hover:bg-white/10 hover:text-white cursor-pointer"
        >
          <X className="h-5 w-5" />
        </button>
      </div>

      <nav className="flex-1 p-3 space-y-1 overflow-y-auto">
        {navItems.map((item) => {
          const Icon = item.icon;
          return (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              onClick={() => setMobileNavOpen(false)}
              className={({ isActive }) =>
                `flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium transition-colors ${
                  isActive
                    ? 'bg-primary text-white shadow-sm ring-1 ring-white/15'
                    : 'text-white/75 hover:bg-white/10 hover:text-white'
                }`
              }
            >
              <Icon className="h-4 w-4 shrink-0" />
              <span>{item.label}</span>
            </NavLink>
          );
        })}
      </nav>

      <div className="p-4 border-t border-white/10 bg-black/15">
        <div className="mb-3">
          <p className="text-xs font-semibold text-white truncate">
            {user?.full_name || 'Staff Member'}
          </p>
          <p className="text-[11px] text-white/65 truncate">
            {user?.phone_number} &bull; {user?.role}
          </p>
        </div>
        <button
          type="button"
          onClick={() => void logout()}
          className="w-full flex items-center justify-center gap-2 rounded-xl border border-white/20 bg-white/5 px-3 py-2 text-xs font-semibold text-white hover:bg-white/15 transition-colors cursor-pointer"
        >
          <LogOut className="h-3.5 w-3.5" />
          Sign Out
        </button>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen flex flex-col lg:flex-row bg-canvas text-slate-900">
      <header className="lg:hidden flex items-center justify-between bg-hearth text-white px-4 py-3 border-b border-white/10">
        <BrandLogo variant="inverted" subtitle={portalSubtitle} />
        <button
          type="button"
          onClick={() => setMobileNavOpen(true)}
          aria-label="Open navigation menu"
          className="rounded-xl border border-white/20 bg-white/10 p-2 text-white hover:bg-white/20 cursor-pointer"
        >
          <Menu className="h-5 w-5" />
        </button>
      </header>

      {mobileNavOpen && (
        <div
          className="fixed inset-0 z-50 flex lg:hidden bg-slate-950/50 backdrop-blur-[1px]"
          onClick={() => setMobileNavOpen(false)}
        >
          <aside
            className="w-68 max-w-[85vw] h-full shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            {sidebarContent}
          </aside>
        </div>
      )}

      <aside className="hidden lg:flex w-64 shrink-0 flex-col">
        {sidebarContent}
      </aside>

      <main className="flex-1 min-w-0 p-5 sm:p-6 lg:p-8 overflow-y-auto">
        <div className="max-w-7xl mx-auto">
          <Outlet />
        </div>
      </main>
    </div>
  );
}
