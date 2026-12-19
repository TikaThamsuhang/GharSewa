import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { QrCode, Save } from 'lucide-react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage } from '../api/client';
import { DataState, PageHeader } from '../components/ui';

export function PlatformSettingsPage() {
  const queryClient = useQueryClient();
  const configQuery = useQuery({
    queryKey: ['admin-platform-config'],
    queryFn: adminApi.getPlatformConfig,
  });

  const [initialized, setInitialized] = useState(false);
  const [model, setModel] = useState<'MANAGED' | 'DIRECT' | 'HYBRID'>('MANAGED');
  const [commissionRate, setCommissionRate] = useState('5.00');
  const [commissionBasis, setCommissionBasis] = useState<'FULL_AMOUNT' | 'LABOUR_ONLY'>('FULL_AMOUNT');
  const [supportPhone, setSupportPhone] = useState('');
  const [supportWhatsapp, setSupportWhatsapp] = useState('');
  const [paymentInstructions, setPaymentInstructions] = useState('');
  const [qrFile, setQrFile] = useState<File | null>(null);
  const [qrPreview, setQrPreview] = useState<string | null>(null);
  const [statusMsg, setStatusMsg] = useState<string | null>(null);
  const [errMsg, setErrMsg] = useState<string | null>(null);

  if (configQuery.data && !initialized) {
    setModel(configQuery.data.active_business_model);
    setCommissionRate(configQuery.data.commission_rate_percent);
    setCommissionBasis(configQuery.data.commission_basis);
    setSupportPhone(configQuery.data.support_phone);
    setSupportWhatsapp(configQuery.data.support_whatsapp);
    setPaymentInstructions(configQuery.data.payment_instructions ?? '');
    setInitialized(true);
  }

  const updateMutation = useMutation({
    mutationFn: () => {
      if (qrFile) {
        const fd = new FormData();
        fd.append('active_business_model', model);
        fd.append('commission_rate_percent', commissionRate);
        fd.append('commission_basis', commissionBasis);
        fd.append('support_phone', supportPhone.trim());
        fd.append('support_whatsapp', supportWhatsapp.trim());
        fd.append('payment_instructions', paymentInstructions.trim());
        fd.append('payment_qr_image', qrFile);
        return adminApi.updatePlatformConfig(fd);
      }
      return adminApi.updatePlatformConfig({
        active_business_model: model,
        commission_rate_percent: commissionRate,
        commission_basis: commissionBasis,
        support_phone: supportPhone.trim(),
        support_whatsapp: supportWhatsapp.trim(),
        payment_instructions: paymentInstructions.trim(),
      });
    },
    onSuccess: async () => {
      setQrFile(null);
      setQrPreview(null);
      await queryClient.invalidateQueries({ queryKey: ['admin-platform-config'] });
      await queryClient.invalidateQueries({ queryKey: ['admin-stats'] });
      setStatusMsg('Platform settings saved and applied across backend & apps.');
      setErrMsg(null);
    },
    onError: (err) => {
      setStatusMsg(null);
      setErrMsg(extractErrorMessage(err));
    },
  });

  const handleSave = (e: FormEvent) => {
    e.preventDefault();
    updateMutation.mutate();
  };

  return (
    <div>
      <PageHeader
        title="Platform Settings & Business Model"
        subtitle="Configure active operating model, GHARSEWA commission rate & basis, and official Support contact channels."
      />

      <DataState
        isLoading={configQuery.isLoading}
        isError={configQuery.isError}
        error={configQuery.error ? extractErrorMessage(configQuery.error) : undefined}
        isEmpty={!configQuery.data}
      >
        <form
          onSubmit={handleSave}
          className="max-w-2xl rounded-2xl border border-hairline bg-white p-6 space-y-5"
        >
          {statusMsg && (
            <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-sm text-emerald-800">
              {statusMsg}
            </div>
          )}
          {errMsg && (
            <div className="rounded-xl border border-rose-200 bg-rose-50 px-4 py-2.5 text-sm text-rose-700">
              {errMsg}
            </div>
          )}

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
              Active Business Model
            </label>
            <select
              value={model}
              onChange={(e) => setModel(e.target.value as 'MANAGED' | 'DIRECT' | 'HYBRID')}
              className="w-full rounded-xl border border-hairline px-3.5 py-2.5 text-sm"
            >
              <option value="MANAGED">MANAGED — GHARSEWA Support Coordinates & Assigns</option>
              <option value="DIRECT">DIRECT — Open Direct Marketplace</option>
              <option value="HYBRID">HYBRID — Reserved for Future Launch</option>
            </select>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
                GHARSEWA Commission (%)
              </label>
              <input
                type="number"
                step="0.01"
                value={commissionRate}
                onChange={(e) => setCommissionRate(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3.5 py-2.5 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
                Commission Basis
              </label>
              <select
                value={commissionBasis}
                onChange={(e) => setCommissionBasis(e.target.value as 'FULL_AMOUNT' | 'LABOUR_ONLY')}
                className="w-full rounded-xl border border-hairline px-3.5 py-2.5 text-sm"
              >
                <option value="FULL_AMOUNT">FULL_AMOUNT (Total Verified Service Amount)</option>
                <option value="LABOUR_ONLY">LABOUR_ONLY (Labour Charge Only)</option>
              </select>
            </div>
          </div>

          <p className="rounded-xl bg-amber-50 border border-amber-200 px-3.5 py-2 text-xs text-amber-800">
            Note: Changing Commission Rate or Commission Basis only applies to future earnings; existing
            historical earning records preserve their snapshot values. Weekly payouts run Mondays for
            Mon–Sun earnings (Asia/Kathmandu).
          </p>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
                Official Support Phone
              </label>
              <input
                type="text"
                value={supportPhone}
                onChange={(e) => setSupportPhone(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3.5 py-2.5 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
                Official Support WhatsApp
              </label>
              <input
                type="text"
                value={supportWhatsapp}
                onChange={(e) => setSupportWhatsapp(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3.5 py-2.5 text-sm"
              />
            </div>
          </div>

          <div className="border-t border-hairline pt-5 space-y-4">
            <div className="flex items-center gap-2 text-sm font-bold text-hearth">
              <QrCode className="h-4 w-4 text-primary" />
              Payment Instructions & QR Code (Shared with Customers)
            </div>
            <p className="text-xs text-slate-500">
              Configure payment instructions and an optional QR image shown on customer booking pages
              and shareable by Customer Support via WhatsApp. Note: Automated demo payments remain strictly
              labelled as DEMO in development.
            </p>
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
                Payment Instructions
              </label>
              <textarea
                rows={4}
                placeholder="e.g. Scan the QR code with eSewa / Khalti / Mobile Banking and include your Booking Reference in remarks. Share the screenshot with GHARSEWA Support on WhatsApp."
                value={paymentInstructions}
                onChange={(e) => setPaymentInstructions(e.target.value)}
                className="w-full rounded-xl border border-hairline px-3.5 py-2.5 text-sm"
              />
            </div>
            <div className="flex flex-col sm:flex-row sm:items-start gap-4">
              <div className="flex-1">
                <label className="block text-xs font-semibold uppercase tracking-wide text-slate-600 mb-1.5">
                  Payment QR Image (PNG / JPG)
                </label>
                <input
                  type="file"
                  accept="image/*"
                  onChange={(e) => {
                    const file = e.target.files?.[0] ?? null;
                    setQrFile(file);
                    setQrPreview(file ? URL.createObjectURL(file) : null);
                  }}
                  className="block w-full text-xs text-slate-600 file:mr-3 file:rounded-xl file:border-0 file:bg-primary-soft file:px-3.5 file:py-2 file:text-xs file:font-semibold file:text-primary hover:file:bg-primary/15 cursor-pointer"
                />
                {qrFile && (
                  <p className="mt-1.5 text-xs text-emerald-700">
                    Selected: {qrFile.name} (will upload when you click Save Platform Settings)
                  </p>
                )}
              </div>
              {(qrPreview || configQuery.data?.payment_qr_url) && (
                <div className="shrink-0 rounded-xl border border-hairline bg-surface-soft p-2 text-center">
                  <img
                    src={qrPreview || configQuery.data?.payment_qr_url || ''}
                    alt="Payment QR preview"
                    className="h-32 w-32 rounded-lg object-contain bg-white border border-hairline"
                  />
                  <p className="mt-1 text-[10px] font-semibold uppercase text-slate-500">
                    {qrPreview ? 'New QR Preview' : 'Current QR'}
                  </p>
                </div>
              )}
            </div>
          </div>

          <button
            type="submit"
            disabled={updateMutation.isPending}
            className="inline-flex items-center gap-2 rounded-xl bg-primary hover:bg-primary-dark px-5 py-2.5 text-sm font-semibold text-white cursor-pointer"
          >
            <Save className="h-4 w-4" />
            {updateMutation.isPending ? 'Saving...' : 'Save Platform Settings'}
          </button>
        </form>
      </DataState>
    </div>
  );
}
