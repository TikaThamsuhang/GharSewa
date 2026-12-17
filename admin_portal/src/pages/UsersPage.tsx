import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Plus, Search, UserCheck, UserX } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatusBadge } from '../components/ui';
import type { AdminUser } from '../types/admin';

export function UsersPage() {
  const queryClient = useQueryClient();
  const [roleFilter, setRoleFilter] = useState('');
  const [activeFilter, setActiveFilter] = useState('');
  const [search, setSearch] = useState('');

  const [targetUser, setTargetUser] = useState<AdminUser | null>(null);
  const [reason, setReason] = useState('');
  const [actionError, setActionError] = useState<string | null>(null);

  const [createSupportOpen, setCreateSupportOpen] = useState(false);
  const [supPhone, setSupPhone] = useState('');
  const [supPassword, setSupPassword] = useState('');
  const [supFirstName, setSupFirstName] = useState('');
  const [supLastName, setSupLastName] = useState('');
  const [supEmail, setSupEmail] = useState('');
  const [supError, setSupError] = useState<string | null>(null);

  const usersQuery = useQuery({
    queryKey: ['admin-users', roleFilter, activeFilter, search],
    queryFn: () =>
      adminApi.getUsers({
        role: roleFilter || undefined,
        is_active: activeFilter || undefined,
        search: search.trim() || undefined,
      }),
  });

  const toggleMutation = useMutation({
    mutationFn: ({
      id,
      is_active,
      note,
    }: {
      id: string;
      is_active: boolean;
      note: string;
    }) => adminApi.toggleUserActive(id, is_active, note),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-users'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-audit-logs'] }),
      ]);
      setTargetUser(null);
      setReason('');
      setActionError(null);
    },
    onError: (err) => setActionError(extractErrorMessage(err)),
  });

  const createSupportMutation = useMutation({
    mutationFn: () =>
      adminApi.createSupportUser({
        phone_number: supPhone.trim(),
        password: supPassword,
        first_name: supFirstName.trim(),
        last_name: supLastName.trim(),
        email: supEmail.trim() || undefined,
      }),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-users'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-stats'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-audit-logs'] }),
      ]);
      setCreateSupportOpen(false);
      setSupPhone('');
      setSupPassword('');
      setSupFirstName('');
      setSupLastName('');
      setSupEmail('');
      setSupError(null);
    },
    onError: (err) => setSupError(extractErrorMessage(err)),
  });

  const handleCreateSupport = (e: FormEvent) => {
    e.preventDefault();
    setSupError(null);
    if (!supPhone.trim() || supPassword.length < 8 || !supFirstName.trim()) {
      setSupError('Phone number, first name, and password (min 8 chars) are required.');
      return;
    }
    createSupportMutation.mutate();
  };

  const users = usersQuery.data ?? [];

  return (
    <div>
      <PageHeader
        title="Users & Support Accounts"
        subtitle="Manage customers, technicians, and Customer Support staff, and suspend or reactivate access."
        action={
          <button
            type="button"
            onClick={() => {
              setSupError(null);
              setCreateSupportOpen(true);
            }}
            className="inline-flex items-center gap-1.5 rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-sm font-semibold text-white cursor-pointer"
          >
            <Plus className="h-4 w-4" /> Provision Support Account
          </button>
        }
      />

      <div className="flex flex-wrap items-center gap-3 mb-5">
        <select
          value={roleFilter}
          onChange={(e) => setRoleFilter(e.target.value)}
          className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
        >
          <option value="">All Roles</option>
          <option value="CUSTOMER">CUSTOMER</option>
          <option value="TECHNICIAN">TECHNICIAN</option>
          <option value="CUSTOMER_SUPPORT">CUSTOMER SUPPORT</option>
          <option value="ADMIN">ADMIN</option>
        </select>

        <select
          value={activeFilter}
          onChange={(e) => setActiveFilter(e.target.value)}
          className="rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm focus:border-primary focus:outline-none"
        >
          <option value="">All Account States</option>
          <option value="true">Active Only</option>
          <option value="false">Suspended Only</option>
        </select>

        <div className="relative flex-1 min-w-[220px] max-w-xs">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search phone, name, email..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full rounded-lg border border-slate-300 bg-white pl-9 pr-3 py-2 text-sm focus:border-primary focus:outline-none"
          />
        </div>
      </div>

      <DataState
        isLoading={usersQuery.isLoading}
        isError={usersQuery.isError}
        error={usersQuery.error ? extractErrorMessage(usersQuery.error) : undefined}
        isEmpty={users.length === 0}
        emptyMessage="No users match the selected filters."
      >
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="min-w-full divide-y divide-slate-200 text-sm">
            <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
              <tr>
                <th className="px-4 py-3">User</th>
                <th className="px-4 py-3">Role</th>
                <th className="px-4 py-3">Phone Verified</th>
                <th className="px-4 py-3">Status</th>
                <th className="px-4 py-3">Joined</th>
                <th className="px-4 py-3 text-right">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {users.map((u) => (
                <tr key={u.id} className="hover:bg-slate-50/60">
                  <td className="px-4 py-3">
                    <p className="font-semibold text-slate-900">{u.full_name || 'Unnamed'}</p>
                    <p className="text-xs text-slate-500">
                      {u.phone_number}
                      {u.email ? ` • ${u.email}` : ''}
                    </p>
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={u.role} />
                  </td>
                  <td className="px-4 py-3 text-xs text-slate-600">
                    {u.phone_verified ? 'Yes' : 'No'}
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={u.is_active ? 'ACTIVE' : 'SUSPENDED'} />
                  </td>
                  <td className="px-4 py-3 text-xs text-slate-500">
                    {new Date(u.created_at).toLocaleDateString()}
                  </td>
                  <td className="px-4 py-3 text-right">
                    <button
                      type="button"
                      onClick={() => {
                        setActionError(null);
                        setReason('');
                        setTargetUser(u);
                      }}
                      className={`inline-flex items-center gap-1 rounded-lg px-2.5 py-1 text-xs font-semibold cursor-pointer ${
                        u.is_active
                          ? 'border border-red-200 bg-red-50 text-red-700 hover:bg-red-100'
                          : 'border border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100'
                      }`}
                    >
                      {u.is_active ? (
                        <>
                          <UserX className="h-3.5 w-3.5" /> Suspend
                        </>
                      ) : (
                        <>
                          <UserCheck className="h-3.5 w-3.5" /> Reactivate
                        </>
                      )}
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </DataState>

      <Modal
        open={Boolean(targetUser)}
        title={
          targetUser
            ? `${targetUser.is_active ? 'Suspend' : 'Reactivate'} User: ${targetUser.full_name || targetUser.phone_number}`
            : ''
        }
        onClose={() => setTargetUser(null)}
      >
        <div className="space-y-4">
          {actionError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {actionError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Reason {targetUser?.is_active ? '(required)' : '(optional)'}
            </label>
            <textarea
              rows={3}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="Document reason for account status change..."
              className="w-full rounded-lg border border-slate-300 p-2.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setTargetUser(null)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              disabled={toggleMutation.isPending}
              onClick={() => {
                if (!targetUser) return;
                if (targetUser.is_active && !reason.trim()) {
                  setActionError('A reason is required when suspending an account.');
                  return;
                }
                toggleMutation.mutate({
                  id: targetUser.id,
                  is_active: !targetUser.is_active,
                  note: reason.trim(),
                });
              }}
              className="rounded-lg bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {toggleMutation.isPending ? 'Updating...' : 'Confirm'}
            </button>
          </div>
        </div>
      </Modal>

      <Modal
        open={createSupportOpen}
        title="Provision Customer Support Staff"
        onClose={() => setCreateSupportOpen(false)}
      >
        <form onSubmit={handleCreateSupport} className="space-y-3">
          {supError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {supError}
            </div>
          )}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">First Name *</label>
              <input
                type="text"
                value={supFirstName}
                onChange={(e) => setSupFirstName(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">Last Name</label>
              <input
                type="text"
                value={supLastName}
                onChange={(e) => setSupLastName(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
              />
            </div>
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">Phone Number *</label>
            <input
              type="text"
              placeholder="98XXXXXXXX"
              value={supPhone}
              onChange={(e) => setSupPhone(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">Email (Optional)</label>
            <input
              type="email"
              value={supEmail}
              onChange={(e) => setSupEmail(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-600 mb-1">
              Initial Password (min 8 chars) *
            </label>
            <input
              type="password"
              value={supPassword}
              onChange={(e) => setSupPassword(e.target.value)}
              className="w-full rounded-xl border border-hairline px-3 py-2 text-sm"
            />
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              onClick={() => setCreateSupportOpen(false)}
              className="rounded-xl border border-hairline px-4 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={createSupportMutation.isPending}
              className="rounded-xl bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {createSupportMutation.isPending ? 'Creating...' : 'Create Support User'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
