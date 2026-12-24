import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { CheckCircle2, CreditCard, MessageCircle, Phone, X } from 'lucide-react';
import {
  customerTokenStorage,
  discoveryApi,
  extractApiError,
  type CustomerBooking,
  type CustomerUser,
  type PlatformConfig,
  type ServiceItem,
} from '../api/discoveryApi';

export function buildWhatsAppUrl(phone: string, message: string): string {
  const digits = phone.replace(/[^\d]/g, '');
  const full =
    digits.startsWith('977')
      ? digits
      : digits.length === 10
        ? `977${digits}`
        : `977${digits.replace(/^0+/, '')}`;
  return `https://wa.me/${full}?text=${encodeURIComponent(message)}`;
}

export function buildTelUrl(phone: string): string {
  const cleaned = phone.replace(/[^\d+]/g, '');
  const normalized =
    cleaned.startsWith('+')
      ? cleaned
      : cleaned.length === 10
        ? `+977${cleaned}`
        : cleaned.startsWith('977')
          ? `+${cleaned}`
          : cleaned;
  return `tel:${normalized}`;
}

export function customerFriendlyStatus(status: string): { label: string; tone: string } {
  switch (status.toUpperCase()) {
    case 'REQUESTED':
      return { label: 'Request Received', tone: 'bg-amber-50 text-amber-800' };
    case 'TECHNICIAN_ASSIGNED':
    case 'TECHNICIAN_DECLINED':
      return { label: 'Finding a Technician', tone: 'bg-amber-50 text-amber-800' };
    case 'TECHNICIAN_ACCEPTED':
    case 'ACCEPTED':
      return { label: 'Technician Confirmed', tone: 'bg-blue-50 text-blue-700' };
    case 'ESTIMATE_RECEIVED':
      return { label: 'Preparing Price Estimate', tone: 'bg-blue-50 text-blue-700' };
    case 'AWAITING_CUSTOMER_APPROVAL':
    case 'QUOTATION_SENT':
      return { label: 'Price Estimate Ready', tone: 'bg-orange-50 text-orange-800' };
    case 'CONFIRMED':
    case 'INSPECTION_SCHEDULED':
      return { label: 'Appointment Confirmed', tone: 'bg-emerald-50 text-emerald-700' };
    case 'IN_PROGRESS':
      return { label: 'Work in Progress', tone: 'bg-blue-50 text-blue-700' };
    case 'WORK_SUBMITTED':
      return { label: 'Work Submitted (Review)', tone: 'bg-orange-50 text-orange-800' };
    case 'AWAITING_PAYMENT':
      return { label: 'Payment Required', tone: 'bg-amber-50 text-amber-800' };
    case 'COMPLETED':
      return { label: 'Completed', tone: 'bg-emerald-50 text-emerald-700' };
    case 'CANCELLED':
    case 'REJECTED':
      return { label: 'Cancelled', tone: 'bg-slate-100 text-slate-700' };
    default:
      return { label: 'Under Review', tone: 'bg-slate-100 text-slate-700' };
  }
}

export function CustomerAuthModal({
  open,
  onClose,
  onAuthenticated,
}: {
  open: boolean;
  onClose: () => void;
  onAuthenticated: (u: CustomerUser) => void;
}) {
  const [mode, setMode] = useState<'login' | 'register' | 'verify'>('login');
  const [phone, setPhone] = useState('');
  const [password, setPassword] = useState('');
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [otp, setOtp] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (!open) return null;

  const submitLogin = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const res = await discoveryApi.login(phone.trim(), password);
      customerTokenStorage.setTokens(res.tokens.access, res.tokens.refresh);
      onAuthenticated(res.user);
      onClose();
    } catch (err) {
      setError(extractApiError(err));
    } finally {
      setBusy(false);
    }
  };

  const submitRegister = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      await discoveryApi.registerCustomer({
        phone_number: phone.trim(),
        password,
        first_name: firstName.trim(),
        last_name: lastName.trim(),
      });
      setMode('verify');
    } catch (err) {
      setError(extractApiError(err));
    } finally {
      setBusy(false);
    }
  };

  const submitVerify = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const res = await discoveryApi.verifyPhone(phone.trim(), otp.trim());
      customerTokenStorage.setTokens(res.tokens.access, res.tokens.refresh);
      onAuthenticated(res.user);
      onClose();
    } catch (err) {
      setError(extractApiError(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-hearth/45 p-4">
      <div className="w-full max-w-md rounded-sm bg-paper border border-hairline overflow-hidden shadow-xl">
        <div className="px-5 py-4 border-b border-hairline flex items-center justify-between">
          <h3 className="font-display text-lg font-bold text-hearth">
            {mode === 'login' ? 'Customer Sign In' : mode === 'register' ? 'Create Account' : 'Verify Phone'}
          </h3>
          <button type="button" onClick={onClose} className="p-1 text-subtle hover:text-ink cursor-pointer">
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="p-5 space-y-3">
          {error && (
            <div className="rounded-sm bg-rose-50 border border-rose-200 px-3 py-2 text-xs text-rose-700">
              {error}
            </div>
          )}

          {mode === 'login' && (
            <form onSubmit={submitLogin} className="space-y-3">
              <input
                type="text"
                placeholder="Phone (e.g., 98XXXXXXXX)"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />
              <input
                type="password"
                placeholder="Password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-sm bg-teal hover:bg-teal-dark py-2.5 text-sm font-semibold text-white cursor-pointer"
              >
                {busy ? 'Signing in...' : 'Sign In'}
              </button>
              <button
                type="button"
                onClick={() => setMode('register')}
                className="w-full text-xs font-semibold text-teal hover:underline cursor-pointer"
              >
                New to GHARSEWA? Create Customer Account
              </button>
            </form>
          )}

          {mode === 'register' && (
            <form onSubmit={submitRegister} className="space-y-3">
              <div className="grid grid-cols-2 gap-2">
                <input
                  type="text"
                  placeholder="First Name"
                  value={firstName}
                  onChange={(e) => setFirstName(e.target.value)}
                  className="rounded-sm border border-hairline px-3 py-2 text-sm"
                />
                <input
                  type="text"
                  placeholder="Last Name"
                  value={lastName}
                  onChange={(e) => setLastName(e.target.value)}
                  className="rounded-sm border border-hairline px-3 py-2 text-sm"
                />
              </div>
              <input
                type="text"
                placeholder="Phone (e.g., 98XXXXXXXX)"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />
              <input
                type="password"
                placeholder="Password (min 8 chars)"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-sm bg-teal hover:bg-teal-dark py-2.5 text-sm font-semibold text-white cursor-pointer"
              >
                {busy ? 'Registering...' : 'Register & Send OTP'}
              </button>
              <button
                type="button"
                onClick={() => setMode('login')}
                className="w-full text-xs font-semibold text-teal hover:underline cursor-pointer"
              >
                Already registered? Sign In
              </button>
            </form>
          )}

          {mode === 'verify' && (
            <form onSubmit={submitVerify} className="space-y-3">
              <p className="text-xs text-muted">Enter verification OTP sent to {phone}:</p>
              <input
                type="text"
                placeholder="6-digit OTP"
                value={otp}
                onChange={(e) => setOtp(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-sm bg-teal py-2.5 text-sm font-semibold text-white cursor-pointer"
              >
                {busy ? 'Verifying...' : 'Verify Phone'}
              </button>
            </form>
          )}
        </div>
      </div>
    </div>
  );
}

export function ServiceRequestModal({
  service,
  user,
  config,
  onClose,
  onOpenAuth,
  onSuccess,
}: {
  service: ServiceItem | null;
  user: CustomerUser | null;
  config?: PlatformConfig;
  onClose: () => void;
  onOpenAuth: () => void;
  onSuccess: () => void;
}) {
  const queryClient = useQueryClient();
  const [problemName, setProblemName] = useState('');
  const [description, setDescription] = useState('');
  const [streetAddress, setStreetAddress] = useState('');
  const [ward, setWard] = useState('15');
  const [landmark, setLandmark] = useState('');
  const [bookingType, setBookingType] = useState<'QUOTE_REQUIRED' | 'INSPECTION_FIRST'>('QUOTE_REQUIRED');
  const [preferredLocal, setPreferredLocal] = useState('');
  const [lat, setLat] = useState('28.042200');
  const [lng, setLng] = useState('82.487200');
  const [photo, setPhoto] = useState<File | null>(null);
  const [confirmed, setConfirmed] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const addressesQuery = useQuery({
    queryKey: ['customer-web-addresses', user?.id],
    queryFn: discoveryApi.getAddresses,
    enabled: Boolean(service && user),
  });

  if (!service) return null;

  const submitRequest = async (e: FormEvent) => {
    e.preventDefault();
    if (!user) {
      onOpenAuth();
      return;
    }
    setError(null);
    setBusy(true);
    try {
      let addrId = addressesQuery.data?.[0]?.id;
      if (!addrId || streetAddress.trim()) {
        const addr = await discoveryApi.createAddress({
          label: 'Home',
          street_address: streetAddress.trim() || 'Ghorahi Service Location',
          ward_number: ward ? Number(ward) : null,
          city: 'Ghorahi',
          district: 'Dang',
          is_default: !addressesQuery.data?.length,
        });
        addrId = addr.id;
      }

      const created = await discoveryApi.createManagedBooking({
        source_channel: 'WEB',
        service_id: service.id,
        address_id: addrId,
        booking_type: bookingType,
        problem_name: problemName.trim() || service.name,
        description: description.trim(),
        location_landmark: landmark.trim(),
        preferred_datetime: preferredLocal ? new Date(preferredLocal).toISOString() : null,
        service_latitude: lat || null,
        service_longitude: lng || null,
      });

      if (photo) {
        await discoveryApi.uploadBookingPhoto(created.id, photo);
      }

      await queryClient.invalidateQueries({ queryKey: ['customer-web-bookings'] });
      setConfirmed(true);
      onSuccess();
    } catch (err) {
      setError(extractApiError(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-hearth/45 p-4">
      <div className="w-full max-w-lg rounded-sm bg-paper border border-hairline overflow-hidden shadow-xl max-h-[90vh] flex flex-col">
        <div className="px-5 py-4 border-b border-hairline flex items-center justify-between">
          <div>
            <p className="text-[11px] font-bold uppercase tracking-wider text-teal">
              GHARSEWA Managed Request
            </p>
            <h3 className="font-display text-lg font-bold text-hearth">{service.name}</h3>
          </div>
          <button type="button" onClick={onClose} className="p-1 text-subtle hover:text-ink cursor-pointer">
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="p-5 overflow-y-auto space-y-4">
          {confirmed ? (
            <div className="text-center py-6 space-y-3">
              <CheckCircle2 className="h-12 w-12 text-emerald-600 mx-auto" />
              <h4 className="font-display text-xl font-bold text-hearth">Request Received</h4>
              <p className="text-sm text-muted">
                Your service request has been received. GHARSEWA Support will contact you shortly.
              </p>
              {config && (
                <p className="text-xs font-semibold text-hearth">
                  Need faster coordination? Call {config.support_phone} or WhatsApp {config.support_whatsapp}.
                </p>
              )}
              <button
                type="button"
                onClick={onClose}
                className="rounded-sm bg-teal px-5 py-2 text-sm font-semibold text-white cursor-pointer"
              >
                Done
              </button>
            </div>
          ) : !user ? (
            <div className="text-center py-4 space-y-3">
              <p className="text-sm text-muted">
                Sign in with your phone number so GHARSEWA Support can coordinate this service and send
                your Price Estimate.
              </p>
              <button
                type="button"
                onClick={onOpenAuth}
                className="rounded-sm bg-teal px-5 py-2.5 text-sm font-semibold text-white cursor-pointer"
              >
                Sign In / Register to Request
              </button>
            </div>
          ) : (
            <form onSubmit={submitRequest} className="space-y-3">
              {error && (
                <div className="rounded-sm bg-rose-50 border border-rose-200 px-3 py-2 text-xs text-rose-700">
                  {error}
                </div>
              )}

              <p className="text-xs text-muted">
                Requesting as <strong>{user.full_name}</strong> ({user.phone_number})
              </p>

              <div className="grid grid-cols-2 gap-2">
                <button
                  type="button"
                  onClick={() => setBookingType('QUOTE_REQUIRED')}
                  className={`rounded-sm border p-2.5 text-left text-xs cursor-pointer ${
                    bookingType === 'QUOTE_REQUIRED'
                      ? 'border-teal bg-teal-soft/50 font-semibold text-hearth'
                      : 'border-hairline text-muted'
                  }`}
                >
                  Price Estimate First
                </button>
                <button
                  type="button"
                  onClick={() => setBookingType('INSPECTION_FIRST')}
                  className={`rounded-sm border p-2.5 text-left text-xs cursor-pointer ${
                    bookingType === 'INSPECTION_FIRST'
                      ? 'border-teal bg-teal-soft/50 font-semibold text-hearth'
                      : 'border-hairline text-muted'
                  }`}
                >
                  On-Site Inspection First
                </button>
              </div>

              <input
                type="text"
                placeholder="What is the issue? (e.g., Tap leaking in kitchen)"
                value={problemName}
                onChange={(e) => setProblemName(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />

              <textarea
                rows={2}
                placeholder="Describe the problem briefly..."
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />

              <div className="grid grid-cols-3 gap-2">
                <input
                  type="text"
                  placeholder={
                    addressesQuery.data?.[0]?.street_address
                      ? `Saved: ${addressesQuery.data[0].street_address}`
                      : 'Street / Tole *'
                  }
                  value={streetAddress}
                  onChange={(e) => setStreetAddress(e.target.value)}
                  className="col-span-2 rounded-sm border border-hairline px-3 py-2 text-sm"
                />
                <input
                  type="number"
                  placeholder="Ward"
                  value={ward}
                  onChange={(e) => setWard(e.target.value)}
                  className="rounded-sm border border-hairline px-3 py-2 text-sm"
                />
              </div>

              <input
                type="text"
                placeholder="Landmark / Directions (optional)"
                value={landmark}
                onChange={(e) => setLandmark(e.target.value)}
                className="w-full rounded-sm border border-hairline px-3 py-2 text-sm"
              />

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <div>
                  <label className="block text-[11px] font-semibold text-muted mb-1">
                    Preferred Date & Time (Optional)
                  </label>
                  <input
                    type="datetime-local"
                    value={preferredLocal}
                    onChange={(e) => setPreferredLocal(e.target.value)}
                    className="w-full rounded-sm border border-hairline px-2.5 py-1.5 text-xs"
                  />
                </div>
                <div>
                  <label className="block text-[11px] font-semibold text-muted mb-1">
                    Map Pin (Lat, Lng)
                  </label>
                  <div className="flex gap-1">
                    <input
                      type="text"
                      value={lat}
                      onChange={(e) => setLat(e.target.value)}
                      className="w-1/2 rounded-sm border border-hairline px-2 py-1.5 text-xs"
                    />
                    <input
                      type="text"
                      value={lng}
                      onChange={(e) => setLng(e.target.value)}
                      className="w-1/2 rounded-sm border border-hairline px-2 py-1.5 text-xs"
                    />
                  </div>
                </div>
              </div>

              <div>
                <label className="block text-[11px] font-semibold text-muted mb-1">
                  Photo Attachment (Optional)
                </label>
                <input
                  type="file"
                  accept="image/*"
                  onChange={(e) => setPhoto(e.target.files?.[0] ?? null)}
                  className="text-xs"
                />
              </div>

              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-sm bg-hearth hover:bg-teal-dark py-2.5 text-sm font-semibold text-white cursor-pointer"
              >
                {busy ? 'Submitting Request...' : 'Submit Service Request'}
              </button>

              {config && (
                <div className="pt-2 border-t border-hairline flex flex-wrap items-center justify-between gap-2 text-xs text-muted">
                  <span>Need help? Contact Support:</span>
                  <div className="inline-flex items-center gap-3">
                    <a
                      href={buildWhatsAppUrl(
                        config.support_whatsapp,
                        `Namaste GHARSEWA Support, I need help booking ${service.name}.`,
                      )}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1 font-semibold text-emerald-700 hover:underline"
                    >
                      <MessageCircle className="h-3.5 w-3.5" />
                      WhatsApp
                    </a>
                    <a
                      href={buildTelUrl(config.support_phone)}
                      className="inline-flex items-center gap-1 font-semibold text-teal hover:underline"
                    >
                      <Phone className="h-3.5 w-3.5" />
                      Call
                    </a>
                  </div>
                </div>
              )}
            </form>
          )}
        </div>
      </div>
    </div>
  );
}

export function MyBookingsDrawer({
  open,
  user,
  config,
  onClose,
}: {
  open: boolean;
  user: CustomerUser | null;
  config?: PlatformConfig;
  onClose: () => void;
}) {
  const queryClient = useQueryClient();
  const [selectedBooking, setSelectedBooking] = useState<CustomerBooking | null>(null);
  const [demoBookingId, setDemoBookingId] = useState<string | null>(null);
  const [selectedPayMethod, setSelectedPayMethod] = useState('ESEWA');
  const [payNotice, setPayNotice] = useState<string | null>(null);

  const bookingsQuery = useQuery({
    queryKey: ['customer-web-bookings', user?.id],
    queryFn: discoveryApi.getBookings,
    enabled: Boolean(open && user),
  });

  const quotesQuery = useQuery({
    queryKey: ['customer-web-quotes', selectedBooking?.id],
    queryFn: () => discoveryApi.getQuotations(selectedBooking!.id),
    enabled: Boolean(selectedBooking),
  });

  const payConfigQuery = useQuery({
    queryKey: ['customer-web-pay-config'],
    queryFn: discoveryApi.getPaymentConfig,
    enabled: Boolean(demoBookingId),
  });

  const refreshBookings = async () => {
    await queryClient.invalidateQueries({ queryKey: ['customer-web-bookings'] });
    await queryClient.invalidateQueries({ queryKey: ['customer-web-quotes'] });
  };

  const actionMutation = useMutation({
    mutationFn: (fn: () => Promise<unknown>) => fn(),
    onSuccess: refreshBookings,
  });

  const simulatePayment = async () => {
    if (!demoBookingId) return;
    setPayNotice(null);
    const init = await discoveryApi.initiatePayment(demoBookingId, selectedPayMethod);
    await discoveryApi.verifyPayment(
      demoBookingId,
      selectedPayMethod,
      init.transaction_reference,
    );
    await refreshBookings();
    setPayNotice(
      `Demo Payment Successful! Method: ${selectedPayMethod} • Ref: ${init.transaction_reference} (Development Simulation).`,
    );
    setDemoBookingId(null);
    setSelectedBooking(null);
  };

  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-hearth/45">
      <div className="w-full max-w-xl bg-paper h-full overflow-y-auto p-6 space-y-5 shadow-2xl">
        <div className="flex items-center justify-between border-b border-hairline pb-3">
          <h3 className="font-display text-xl font-bold text-hearth">My Service Requests & Bookings</h3>
          <button type="button" onClick={onClose} className="p-1 text-subtle hover:text-ink cursor-pointer">
            <X className="h-5 w-5" />
          </button>
        </div>

        {payNotice && (
          <div className="rounded-sm border border-emerald-200 bg-emerald-50 p-3 text-xs text-emerald-800">
            {payNotice}
          </div>
        )}

        {config && (
          <div className="rounded-sm border border-hairline bg-canvas p-3 text-xs flex flex-wrap items-center justify-between gap-2">
            <span>Need help from GHARSEWA Support?</span>
            <div className="inline-flex items-center gap-3 font-semibold">
              <a
                href={buildWhatsAppUrl(
                  config.support_whatsapp,
                  'Namaste GHARSEWA Support, I need assistance with my booking.',
                )}
                target="_blank"
                rel="noreferrer"
                className="inline-flex items-center gap-1 text-emerald-700 hover:underline"
              >
                <MessageCircle className="h-3.5 w-3.5" />
                Chat on WhatsApp
              </a>
              <a
                href={buildTelUrl(config.support_phone)}
                className="inline-flex items-center gap-1 text-teal hover:underline"
              >
                <Phone className="h-3.5 w-3.5" />
                Call Support
              </a>
            </div>
          </div>
        )}

        {demoBookingId && (
          <div className="rounded-sm border border-amber-300 bg-amber-50 p-4 space-y-3">
            <p className="text-xs font-bold uppercase text-amber-900">
              Demo Mode — No Real Money Will Be Charged
            </p>
            <div className="grid grid-cols-2 gap-2">
              {(payConfigQuery.data?.available_methods ?? [
                { code: 'ESEWA', label: 'eSewa (Demo)' },
                { code: 'KHALTI', label: 'Khalti (Demo)' },
                { code: 'BANK_TRANSFER', label: 'Bank Transfer (Demo)' },
              ]).map((m) => (
                <button
                  key={m.code}
                  type="button"
                  onClick={() => setSelectedPayMethod(m.code)}
                  className={`rounded-sm border p-2 text-xs font-semibold cursor-pointer ${
                    selectedPayMethod === m.code
                      ? 'border-teal bg-teal text-white'
                      : 'border-hairline bg-white text-hearth'
                  }`}
                >
                  {m.label}
                </button>
              ))}
            </div>
            <div className="flex gap-2">
              <button
                type="button"
                onClick={() => void simulatePayment()}
                className="rounded-sm bg-teal px-4 py-2 text-xs font-semibold text-white cursor-pointer"
              >
                Confirm Simulated Payment
              </button>
              <button
                type="button"
                onClick={() => setDemoBookingId(null)}
                className="rounded-sm border border-hairline bg-white px-4 py-2 text-xs font-semibold cursor-pointer"
              >
                Cancel
              </button>
            </div>
          </div>
        )}

        {bookingsQuery.isLoading ? (
          <p className="text-sm text-muted">Loading bookings...</p>
        ) : !(bookingsQuery.data ?? []).length ? (
          <p className="text-sm text-muted">No bookings yet. Select a service to submit a request.</p>
        ) : (
          <div className="space-y-3">
            {(bookingsQuery.data ?? []).map((b) => {
              const badge = customerFriendlyStatus(b.status);
              const isOpen = selectedBooking?.id === b.id;
              const isManaged = (b.business_model || 'MANAGED').toUpperCase() === 'MANAGED';
              const customerPhotos = (b.attachments ?? []).filter((a) => a.attachment_type === 'CUSTOMER_PHOTO');
              const beforePhotos = (b.attachments ?? []).filter((a) => a.attachment_type === 'BEFORE_PHOTO');
              const afterPhotos = (b.attachments ?? []).filter((a) => a.attachment_type === 'AFTER_PHOTO');
              return (
                <div key={b.id} className="rounded-sm border border-hairline bg-canvas p-4 space-y-2.5">
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <h4 className="font-display text-base font-bold text-hearth">{b.service_name}</h4>
                      <p className="text-xs text-muted">
                        {b.problem_name || b.description} &bull; {b.address.city}
                      </p>
                      {b.scheduled_appointment_at && (
                        <p className="text-[11px] font-medium text-teal mt-0.5">
                          Appointment: {new Date(b.scheduled_appointment_at).toLocaleString()}
                        </p>
                      )}
                    </div>
                    <span className={`rounded-xs px-2 py-0.5 text-[11px] font-semibold ${badge.tone}`}>
                      {badge.label}
                    </span>
                  </div>

                  {b.final_price && (
                    <p className="text-xs font-bold text-hearth">Approved Price: NPR {b.final_price}</p>
                  )}

                  {isManaged && (b.status === 'AWAITING_PAYMENT' || b.status === 'CONFIRMED') && (config?.payment_instructions || config?.payment_qr_url) && (
                    <div className="rounded-sm border border-amber-200 bg-amber-50/70 p-3 text-xs space-y-2">
                      <p className="font-bold text-amber-900">Payment Instructions</p>
                      <div className="flex flex-col sm:flex-row gap-3 items-start">
                        {config.payment_qr_url && (
                          <a href={config.payment_qr_url} target="_blank" rel="noreferrer" className="shrink-0">
                            <img
                              src={config.payment_qr_url}
                              alt="GHARSEWA payment QR"
                              className="h-24 w-24 rounded-sm border border-hairline bg-white object-contain"
                            />
                          </a>
                        )}
                        <div className="space-y-1 text-[11px] text-amber-950">
                          {config.payment_instructions && (
                            <p className="whitespace-pre-line">{config.payment_instructions}</p>
                          )}
                          <p className="font-semibold">
                            Reference: #{b.id.slice(0, 8).toUpperCase()}
                            {b.final_price ? ` • Amount: NPR ${b.final_price}` : ''}
                          </p>
                        </div>
                      </div>
                    </div>
                  )}

                  <div className="flex flex-wrap gap-2">
                    <button
                      type="button"
                      onClick={() => setSelectedBooking(isOpen ? null : b)}
                      className="rounded-sm border border-hairline bg-white px-3 py-1.5 text-xs font-semibold text-hearth cursor-pointer"
                    >
                      {isOpen ? 'Hide Details' : 'View Details, Estimates & Photos'}
                    </button>

                    {!isManaged && b.status === 'WORK_SUBMITTED' && (
                      <button
                        type="button"
                        onClick={() =>
                          actionMutation.mutate(() => discoveryApi.confirmCompletion(b.id))
                        }
                        className="rounded-sm bg-teal px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                      >
                        Confirm Work & Pay
                      </button>
                    )}

                    {b.status === 'AWAITING_PAYMENT' && (
                      <button
                        type="button"
                        onClick={() => setDemoBookingId(b.id)}
                        className="inline-flex items-center gap-1 rounded-sm bg-hearth px-3 py-1.5 text-xs font-semibold text-white cursor-pointer"
                      >
                        <CreditCard className="h-3.5 w-3.5" /> Pay Now (eSewa / Khalti / Bank)
                      </button>
                    )}

                    {config && (
                      <a
                        href={buildWhatsAppUrl(
                          config.support_whatsapp,
                          `Namaste GHARSEWA Support, I need assistance with Booking #${b.id.slice(0, 8).toUpperCase()} (${b.service_name}).`,
                        )}
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex items-center gap-1 rounded-sm border border-emerald-200 bg-emerald-50 px-3 py-1.5 text-xs font-semibold text-emerald-700 hover:bg-emerald-100"
                      >
                        <MessageCircle className="h-3.5 w-3.5" /> Contact Support
                      </a>
                    )}
                  </div>

                  {isOpen && (
                    <div className="border-t border-hairline pt-3 space-y-2.5 text-xs">
                      {isManaged && (
                        <div className="rounded-sm bg-teal-soft/40 border border-teal/20 p-2.5 text-[11px] text-hearth">
                          Managed by <strong>GHARSEWA Support</strong>. To approve estimates, confirm
                          completed work, share payment screenshots, or reschedule, message or call our
                          Support team using the button above.
                        </div>
                      )}
                      {b.payment_summary?.status === 'PAID' && (
                        <div className="rounded-sm bg-emerald-50 border border-emerald-200 p-2 text-emerald-800 space-y-1.5">
                          <p>
                            Paid NPR {b.payment_summary.amount} via {b.payment_summary.payment_method}
                            {b.payment_summary.is_demo ? ' (DEMO)' : ''}
                            {b.payment_summary.transaction_reference
                              ? ` • Ref: ${b.payment_summary.transaction_reference}`
                              : ''}
                          </p>
                          {b.payment_summary.receipt_url && (
                            <a
                              href={b.payment_summary.receipt_url}
                              target="_blank"
                              rel="noreferrer"
                              className="inline-flex items-center gap-1 text-[11px] font-semibold underline text-emerald-900"
                            >
                              View Payment Receipt
                            </a>
                          )}
                        </div>
                      )}
                      {(customerPhotos.length > 0 || beforePhotos.length > 0 || afterPhotos.length > 0) && (
                        <div className="space-y-2">
                          {[
                            ['Problem Photos', customerPhotos],
                            ['Before Work', beforePhotos],
                            ['After Work', afterPhotos],
                          ]
                            .filter(([, list]) => (list as typeof customerPhotos).length > 0)
                            .map(([title, list]) => (
                              <div key={title as string} className="space-y-1">
                                <p className="font-semibold text-hearth">{title as string}</p>
                                <div className="flex flex-wrap gap-2">
                                  {(list as typeof customerPhotos).map((att) => (
                                    <a key={att.id} href={att.file} target="_blank" rel="noreferrer">
                                      <img
                                        src={att.file}
                                        alt={title as string}
                                        className="h-16 w-16 rounded-sm border border-hairline object-cover"
                                      />
                                    </a>
                                  ))}
                                </div>
                              </div>
                            ))}
                        </div>
                      )}
                      {(quotesQuery.data ?? []).map((q) => (
                        <div key={q.id} className="rounded-sm bg-white border border-hairline p-2.5 space-y-1.5">
                          <div className="flex justify-between font-semibold">
                            <span>Price Estimate v{q.version} — NPR {q.total_amount}</span>
                            <span>{q.status}</span>
                          </div>
                          {q.description && <p className="text-muted">{q.description}</p>}
                          {q.customer_response_at && (
                            <p className="text-[11px] text-emerald-700">
                              Recorded {q.status.toLowerCase()} on{' '}
                              {new Date(q.customer_response_at).toLocaleString()}
                              {q.approval_channel ? ` via ${q.approval_channel}` : ''}
                            </p>
                          )}
                          {!isManaged && q.status === 'PENDING' && (
                            <div className="flex gap-2 pt-1">
                              <button
                                type="button"
                                onClick={() =>
                                  actionMutation.mutate(() =>
                                    discoveryApi.approveQuotation(b.id, q.id),
                                  )
                                }
                                className="rounded-sm bg-teal px-3 py-1 text-white font-semibold cursor-pointer"
                              >
                                Accept Price Estimate
                              </button>
                              <button
                                type="button"
                                onClick={() =>
                                  actionMutation.mutate(() =>
                                    discoveryApi.rejectQuotation(b.id, q.id, 'Customer declined on web'),
                                  )
                                }
                                className="rounded-sm border border-rose-200 bg-rose-50 px-3 py-1 text-rose-700 font-semibold cursor-pointer"
                              >
                                Decline
                              </button>
                            </div>
                          )}
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
}
