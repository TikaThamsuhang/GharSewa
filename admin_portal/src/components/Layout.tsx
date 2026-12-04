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
  LogOut,
} from 'lucide-react';
import { useAuth } from '../auth/AuthContext';

const navItems = [
  { to: '/', label: 'Overview', icon: LayoutDashboard, end: true },
  { to: '/technicians', label: 'Technicians', icon: ShieldCheck },
  { to: '/bookings', label: 'Bookings & Disputes', icon: CalendarCheck },
  { to: '/catalog', label: 'Service Catalog', icon: Wrench },
  { to: '/users', label: 'Users', icon: Users },
  { to: '/complaints', label: 'Complaints', icon: MessageSquareWarning },
  { to: '/financials', label: 'Quotes & Payments', icon: Receipt },
  { to: '/audit', label: 'Reviews & Audit Logs', icon: FileSearch },
];

export function Layout() {
  const { user, logout } = useAuth();

  return (
    <div className="min-h-screen flex bg-slate-50 text-slate-900">
      <aside className="w-64 bg-slate-900 text-slate-100 flex flex-col shrink-0">
        <div className="px-5 py-5 border-b border-slate-800">
          <div className="flex items-center gap-2.5">
            <div className="h-9 w-9 rounded-lg bg-primary flex items-center justify-center font-bold text-white tracking-wide">
              GS
            </div>
            <div>
              <p className="font-bold text-base tracking-tight text-white">GHARSEWA</p>
              <p className="text-[11px] uppercase tracking-wider text-teal-300">
                Admin Operations
              </p>
            </div>
          </div>
        </div>

        <nav className="flex-1 p-3 space-y-1 overflow-y-auto">
          {navItems.map((item) => {
            const Icon = item.icon;
            return (
              <NavLink
                key={item.to}
                to={item.to}
                end={item.end}
                className={({ isActive }) =>
                  `flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-colors ${
                    isActive
                      ? 'bg-primary text-white shadow-sm'
                      : 'text-slate-300 hover:bg-slate-800 hover:text-white'
                  }`
                }
              >
                <Icon className="h-4 w-4 shrink-0" />
                <span>{item.label}</span>
              </NavLink>
            );
          })}
        </nav>

        <div className="p-4 border-t border-slate-800 bg-slate-950/50">
          <div className="mb-3">
            <p className="text-xs font-semibold text-white truncate">
              {user?.full_name || 'Administrator'}
            </p>
            <p className="text-xs text-slate-400 truncate">{user?.phone_number}</p>
          </div>
          <button
            type="button"
            onClick={() => void logout()}
            className="w-full flex items-center justify-center gap-2 rounded-lg border border-slate-700 px-3 py-2 text-xs font-semibold text-slate-200 hover:bg-slate-800 transition-colors cursor-pointer"
          >
            <LogOut className="h-3.5 w-3.5" />
            Sign Out
          </button>
        </div>
      </aside>

      <main className="flex-1 min-w-0 p-6 lg:p-8 overflow-y-auto">
        <div className="max-w-7xl mx-auto">
          <Outlet />
        </div>
      </main>
    </div>
  );
}
