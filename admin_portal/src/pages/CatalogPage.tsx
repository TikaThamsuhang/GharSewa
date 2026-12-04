import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Pencil, Plus } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, Modal, PageHeader, StatusBadge } from '../components/ui';
import type { ServiceCategory, ServiceItem } from '../types/admin';

export function CatalogPage() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<'categories' | 'services'>('categories');
  const [serviceCatFilter, setServiceCatFilter] = useState('');
  const [serviceSearch, setServiceSearch] = useState('');

  const [catModalOpen, setCatModalOpen] = useState(false);
  const [editingCat, setEditingCat] = useState<ServiceCategory | null>(null);
  const [catName, setCatName] = useState('');
  const [catDesc, setCatDesc] = useState('');
  const [catOrder, setCatOrder] = useState(0);
  const [catActive, setCatActive] = useState(true);
  const [catError, setCatError] = useState<string | null>(null);

  const [svcModalOpen, setSvcModalOpen] = useState(false);
  const [editingSvc, setEditingSvc] = useState<ServiceItem | null>(null);
  const [svcCategoryId, setSvcCategoryId] = useState('');
  const [svcName, setSvcName] = useState('');
  const [svcDesc, setSvcDesc] = useState('');
  const [svcActive, setSvcActive] = useState(true);
  const [svcError, setSvcError] = useState<string | null>(null);

  const categoriesQuery = useQuery({
    queryKey: ['admin-categories'],
    queryFn: adminApi.getCategories,
  });

  const servicesQuery = useQuery({
    queryKey: ['admin-services', serviceCatFilter, serviceSearch],
    queryFn: () =>
      adminApi.getServices({
        category_id: serviceCatFilter || undefined,
        search: serviceSearch.trim() || undefined,
      }),
  });

  const saveCategoryMutation = useMutation({
    mutationFn: () => {
      const payload = {
        name: catName.trim(),
        description: catDesc.trim(),
        display_order: Number(catOrder) || 0,
        is_active: catActive,
      };
      return editingCat
        ? adminApi.updateCategory(editingCat.id, payload)
        : adminApi.createCategory(payload);
    },
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-categories'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-services'] }),
      ]);
      setCatModalOpen(false);
      setCatError(null);
    },
    onError: (err) => setCatError(extractErrorMessage(err)),
  });

  const toggleCategoryMutation = useMutation({
    mutationFn: (cat: ServiceCategory) =>
      adminApi.updateCategory(cat.id, { is_active: !cat.is_active }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['admin-categories'] }),
  });

  const saveServiceMutation = useMutation({
    mutationFn: () => {
      const payload = {
        category_id: svcCategoryId,
        name: svcName.trim(),
        description: svcDesc.trim(),
        is_active: svcActive,
      };
      return editingSvc
        ? adminApi.updateService(editingSvc.id, payload)
        : adminApi.createService(payload);
    },
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-services'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-categories'] }),
      ]);
      setSvcModalOpen(false);
      setSvcError(null);
    },
    onError: (err) => setSvcError(extractErrorMessage(err)),
  });

  const toggleServiceMutation = useMutation({
    mutationFn: (svc: ServiceItem) =>
      adminApi.updateService(svc.id, { is_active: !svc.is_active }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['admin-services'] }),
  });

  const categories = categoriesQuery.data ?? [];
  const services = servicesQuery.data ?? [];

  const openCategoryModal = (cat?: ServiceCategory) => {
    setCatError(null);
    if (cat) {
      setEditingCat(cat);
      setCatName(cat.name);
      setCatDesc(cat.description);
      setCatOrder(cat.display_order);
      setCatActive(cat.is_active);
    } else {
      setEditingCat(null);
      setCatName('');
      setCatDesc('');
      setCatOrder(categories.length + 1);
      setCatActive(true);
    }
    setCatModalOpen(true);
  };

  const openServiceModal = (svc?: ServiceItem) => {
    setSvcError(null);
    if (svc) {
      setEditingSvc(svc);
      setSvcCategoryId(svc.category_id);
      setSvcName(svc.name);
      setSvcDesc(svc.description);
      setSvcActive(svc.is_active);
    } else {
      setEditingSvc(null);
      setSvcCategoryId(categories[0]?.id ?? '');
      setSvcName('');
      setSvcDesc('');
      setSvcActive(true);
    }
    setSvcModalOpen(true);
  };

  const submitCategory = (e: FormEvent) => {
    e.preventDefault();
    if (!catName.trim()) {
      setCatError('Category name is required.');
      return;
    }
    saveCategoryMutation.mutate();
  };

  const submitService = (e: FormEvent) => {
    e.preventDefault();
    if (!svcCategoryId || !svcName.trim()) {
      setSvcError('Category and service name are required.');
      return;
    }
    saveServiceMutation.mutate();
  };

  return (
    <div>
      <PageHeader
        title="Service Catalog Management"
        subtitle="Create, reorder, edit, and activate or deactivate service categories and individual offerings."
        action={
          <button
            type="button"
            onClick={() =>
              tab === 'categories' ? openCategoryModal() : openServiceModal()
            }
            className="inline-flex items-center gap-1.5 rounded-lg bg-primary hover:bg-primary-dark px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
          >
            <Plus className="h-4 w-4" />
            {tab === 'categories' ? 'New Category' : 'New Service'}
          </button>
        }
      />

      <div className="flex gap-2 mb-5">
        <button
          type="button"
          onClick={() => setTab('categories')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'categories'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Categories ({categories.length})
        </button>
        <button
          type="button"
          onClick={() => setTab('services')}
          className={`rounded-lg px-4 py-2 text-xs font-semibold cursor-pointer ${
            tab === 'services'
              ? 'bg-primary text-white'
              : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
          }`}
        >
          Services ({services.length})
        </button>
      </div>

      {tab === 'categories' ? (
        <DataState
          isLoading={categoriesQuery.isLoading}
          isError={categoriesQuery.isError}
          error={
            categoriesQuery.error ? extractErrorMessage(categoriesQuery.error) : undefined
          }
          isEmpty={categories.length === 0}
          emptyMessage="No categories defined yet."
        >
          <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
            <table className="min-w-full divide-y divide-slate-200 text-sm">
              <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                <tr>
                  <th className="px-4 py-3">Order</th>
                  <th className="px-4 py-3">Name</th>
                  <th className="px-4 py-3">Services</th>
                  <th className="px-4 py-3">Status</th>
                  <th className="px-4 py-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {categories.map((cat) => (
                  <tr key={cat.id} className="hover:bg-slate-50/60">
                    <td className="px-4 py-3 font-mono text-xs text-slate-500">
                      {cat.display_order}
                    </td>
                    <td className="px-4 py-3">
                      <p className="font-semibold text-slate-900">{cat.name}</p>
                      {cat.description && (
                        <p className="text-xs text-slate-500 line-clamp-1">{cat.description}</p>
                      )}
                    </td>
                    <td className="px-4 py-3 text-slate-700">{cat.services_count}</td>
                    <td className="px-4 py-3">
                      <StatusBadge status={cat.is_active ? 'ACTIVE' : 'INACTIVE'} />
                    </td>
                    <td className="px-4 py-3 text-right space-x-2 whitespace-nowrap">
                      <button
                        type="button"
                        onClick={() => openCategoryModal(cat)}
                        className="inline-flex items-center gap-1 rounded border border-slate-300 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer"
                      >
                        <Pencil className="h-3 w-3" /> Edit
                      </button>
                      <button
                        type="button"
                        disabled={toggleCategoryMutation.isPending}
                        onClick={() => toggleCategoryMutation.mutate(cat)}
                        className="rounded border border-slate-300 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer"
                      >
                        {cat.is_active ? 'Deactivate' : 'Activate'}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </DataState>
      ) : (
        <>
          <div className="flex flex-wrap gap-3 mb-4">
            <select
              value={serviceCatFilter}
              onChange={(e) => setServiceCatFilter(e.target.value)}
              className="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-sm focus:border-primary focus:outline-none"
            >
              <option value="">All Categories</option>
              {categories.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
            </select>
            <input
              type="text"
              placeholder="Search services..."
              value={serviceSearch}
              onChange={(e) => setServiceSearch(e.target.value)}
              className="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-sm focus:border-primary focus:outline-none"
            />
          </div>

          <DataState
            isLoading={servicesQuery.isLoading}
            isError={servicesQuery.isError}
            error={servicesQuery.error ? extractErrorMessage(servicesQuery.error) : undefined}
            isEmpty={services.length === 0}
            emptyMessage="No services found."
          >
            <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
              <table className="min-w-full divide-y divide-slate-200 text-sm">
                <thead className="bg-slate-50 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                  <tr>
                    <th className="px-4 py-3">Service</th>
                    <th className="px-4 py-3">Category</th>
                    <th className="px-4 py-3">Status</th>
                    <th className="px-4 py-3 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {services.map((svc) => (
                    <tr key={svc.id} className="hover:bg-slate-50/60">
                      <td className="px-4 py-3">
                        <p className="font-semibold text-slate-900">{svc.name}</p>
                        {svc.description && (
                          <p className="text-xs text-slate-500 line-clamp-1">{svc.description}</p>
                        )}
                      </td>
                      <td className="px-4 py-3 text-slate-700">{svc.category_name}</td>
                      <td className="px-4 py-3">
                        <StatusBadge status={svc.is_active ? 'ACTIVE' : 'INACTIVE'} />
                      </td>
                      <td className="px-4 py-3 text-right space-x-2 whitespace-nowrap">
                        <button
                          type="button"
                          onClick={() => openServiceModal(svc)}
                          className="inline-flex items-center gap-1 rounded border border-slate-300 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer"
                        >
                          <Pencil className="h-3 w-3" /> Edit
                        </button>
                        <button
                          type="button"
                          disabled={toggleServiceMutation.isPending}
                          onClick={() => toggleServiceMutation.mutate(svc)}
                          className="rounded border border-slate-300 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer"
                        >
                          {svc.is_active ? 'Deactivate' : 'Activate'}
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </DataState>
        </>
      )}

      <Modal
        open={catModalOpen}
        title={editingCat ? `Edit Category: ${editingCat.name}` : 'Create Category'}
        onClose={() => setCatModalOpen(false)}
      >
        <form onSubmit={submitCategory} className="space-y-4">
          {catError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {catError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Name</label>
            <input
              type="text"
              value={catName}
              onChange={(e) => setCatName(e.target.value)}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Description
            </label>
            <textarea
              rows={2}
              value={catDesc}
              onChange={(e) => setCatDesc(e.target.value)}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div className="flex items-center gap-4">
            <div className="w-32">
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Display Order
              </label>
              <input
                type="number"
                value={catOrder}
                onChange={(e) => setCatOrder(Number(e.target.value))}
                className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
              />
            </div>
            <label className="flex items-center gap-2 text-sm font-medium text-slate-700 mt-4">
              <input
                type="checkbox"
                checked={catActive}
                onChange={(e) => setCatActive(e.target.checked)}
              />
              Active
            </label>
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setCatModalOpen(false)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={saveCategoryMutation.isPending}
              className="rounded-lg bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {saveCategoryMutation.isPending ? 'Saving...' : 'Save Category'}
            </button>
          </div>
        </form>
      </Modal>

      <Modal
        open={svcModalOpen}
        title={editingSvc ? `Edit Service: ${editingSvc.name}` : 'Create Service'}
        onClose={() => setSvcModalOpen(false)}
      >
        <form onSubmit={submitService} className="space-y-4">
          {svcError && (
            <div className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-700">
              {svcError}
            </div>
          )}
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Category</label>
            <select
              value={svcCategoryId}
              onChange={(e) => setSvcCategoryId(e.target.value)}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            >
              {categories.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Name</label>
            <input
              type="text"
              value={svcName}
              onChange={(e) => setSvcName(e.target.value)}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Description
            </label>
            <textarea
              rows={2}
              value={svcDesc}
              onChange={(e) => setSvcDesc(e.target.value)}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-primary focus:outline-none"
            />
          </div>
          <label className="flex items-center gap-2 text-sm font-medium text-slate-700">
            <input
              type="checkbox"
              checked={svcActive}
              onChange={(e) => setSvcActive(e.target.checked)}
            />
            Active
          </label>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setSvcModalOpen(false)}
              className="rounded-lg border border-slate-300 px-4 py-2 text-xs font-semibold text-slate-700 cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={saveServiceMutation.isPending}
              className="rounded-lg bg-primary hover:bg-primary-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
            >
              {saveServiceMutation.isPending ? 'Saving...' : 'Save Service'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
