import axios from 'axios';

const API_BASE_URL =
  import.meta.env.VITE_API_BASE_URL || 'http://127.0.0.1:8000/api/v1';

const TOKEN_KEY = 'gharsewa_customer_web_access';
const REFRESH_KEY = 'gharsewa_customer_web_refresh';

export const customerTokenStorage = {
  getAccess: () => localStorage.getItem(TOKEN_KEY),
  getRefresh: () => localStorage.getItem(REFRESH_KEY),
  setTokens: (access: string, refresh: string) => {
    localStorage.setItem(TOKEN_KEY, access);
    localStorage.setItem(REFRESH_KEY, refresh);
  },
  clear: () => {
    localStorage.removeItem(TOKEN_KEY);
    localStorage.removeItem(REFRESH_KEY);
  },
};

const publicClient = axios.create({
  baseURL: API_BASE_URL,
  timeout: 12000,
  headers: { 'Content-Type': 'application/json' },
});

const authClient = axios.create({
  baseURL: API_BASE_URL,
  timeout: 15000,
  headers: { 'Content-Type': 'application/json' },
});

authClient.interceptors.request.use((config) => {
  const token = customerTokenStorage.getAccess();
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

export interface PlatformConfig {
  active_business_model: 'MANAGED' | 'DIRECT' | 'HYBRID';
  managed_services_enabled: boolean;
  direct_marketplace_enabled: boolean;
  demo_mode_enabled: boolean;
  support_phone: string;
  support_whatsapp: string;
  payment_instructions?: string;
  payment_qr_url?: string | null;
  currency: string;
}

export interface ServiceAvailability {
  service_id: string;
  service_name: string;
  availability_status: 'AVAILABLE' | 'LIMITED' | 'UNAVAILABLE';
  available_technician_count: number;
}

export interface ServiceCategory {
  id: string;
  name: string;
  slug: string;
  description: string;
  icon: string;
  display_order: number;
}

export interface ServiceItem {
  id: string;
  category_id: string;
  category_name: string;
  category_slug: string;
  name: string;
  slug: string;
  description: string;
}

export interface TechnicianOffering {
  id: string;
  service_id: string;
  service_name: string;
  category_name: string;
  category_slug: string;
  description: string;
  min_price: string | null;
  max_price: string | null;
  is_active: boolean;
}

export interface TechnicianServiceArea {
  id: string;
  city: string;
  district: string;
  ward_number: number | null;
  is_active: boolean;
}

export interface PublicTechnician {
  id: string;
  full_name: string;
  profile_photo: string | null;
  bio: string;
  years_experience: number;
  is_verified: boolean;
  is_available: boolean;
  average_rating: string;
  total_reviews: number;
  services: TechnicianOffering[];
  service_areas: TechnicianServiceArea[];
}

export interface CustomerUser {
  id: string;
  phone_number: string;
  first_name: string;
  last_name: string;
  full_name: string;
  role: string;
  phone_verified: boolean;
}

export interface CustomerAddress {
  id: string;
  label: string;
  street_address: string;
  ward_number: number | null;
  city: string;
  district: string;
  province: string;
  latitude: string | null;
  longitude: string | null;
  is_default: boolean;
}

export interface CustomerBooking {
  id: string;
  booking_type: 'QUOTE_REQUIRED' | 'INSPECTION_FIRST';
  business_model: string;
  status: string;
  service_id: string;
  service_name: string;
  problem_name: string;
  technician_name: string;
  urgency: string;
  preferred_datetime: string | null;
  scheduled_appointment_at: string | null;
  location_landmark: string;
  description: string;
  final_price: string | null;
  address: CustomerAddress;
  attachments: Array<{
    id: string;
    file: string;
    attachment_type: string;
    source_channel?: string;
    provided_by_name?: string | null;
  }>;
  payment_summary: {
    id: string;
    amount: string;
    currency: string;
    payment_method: string;
    status: string;
    transaction_reference: string;
    is_demo: boolean;
    receipt_url?: string | null;
    paid_at: string | null;
  } | null;
  created_at: string;
}

export interface CustomerQuotation {
  id: string;
  booking_id: string;
  version: number;
  is_change_order: boolean;
  labour_cost: string;
  material_cost: string;
  additional_cost: string;
  total_amount: string;
  description: string;
  status: string;
  approval_channel?: string;
  customer_response_at?: string | null;
  valid_until: string;
  items: Array<{
    name: string;
    description?: string;
    quantity: number;
    unit?: string;
    unit_price: string;
    total: string;
  }>;
}

export interface PaymentConfig {
  demo_mode_enabled: boolean;
  currency: string;
  available_methods: Array<{
    code: string;
    label: string;
    is_demo: boolean;
  }>;
}

interface ApiEnvelope<T> {
  success: boolean;
  data: T;
  error?: { message?: string };
}

export const discoveryApi = {
  async getConfig(): Promise<PlatformConfig> {
    const resp = await publicClient.get<ApiEnvelope<PlatformConfig>>('/config/');
    return resp.data.data;
  },

  async getCategories(): Promise<ServiceCategory[]> {
    const resp = await publicClient.get<ApiEnvelope<ServiceCategory[]>>(
      '/services/categories/',
    );
    return resp.data.data;
  },

  async getServices(params?: {
    category?: string;
    search?: string;
  }): Promise<ServiceItem[]> {
    const resp = await publicClient.get<ApiEnvelope<ServiceItem[]>>('/services/', {
      params,
    });
    return resp.data.data;
  },

  async getServiceAvailability(
    serviceId: string,
    params?: { ward_number?: number },
  ): Promise<ServiceAvailability> {
    const resp = await publicClient.get<ApiEnvelope<ServiceAvailability>>(
      `/services/${serviceId}/availability/`,
      { params },
    );
    return resp.data.data;
  },

  async getTechnicians(params?: {
    category?: string;
    service?: string;
    search?: string;
    city?: string;
    is_available?: boolean;
  }): Promise<PublicTechnician[]> {
    const resp = await publicClient.get<ApiEnvelope<PublicTechnician[]>>(
      '/technicians/',
      { params },
    );
    return resp.data.data;
  },

  async login(phone_number: string, password: string) {
    const resp = await publicClient.post<
      ApiEnvelope<{ user: CustomerUser; tokens: { access: string; refresh: string } }>
    >('/auth/login/', { phone_number, password });
    return resp.data.data;
  },

  async registerCustomer(payload: {
    phone_number: string;
    password: string;
    first_name: string;
    last_name: string;
  }) {
    const resp = await publicClient.post<ApiEnvelope<CustomerUser>>('/auth/register/', {
      ...payload,
      role: 'CUSTOMER',
    });
    return resp.data.data;
  },

  async verifyPhone(phone_number: string, otp: string) {
    const resp = await publicClient.post<
      ApiEnvelope<{ user: CustomerUser; tokens: { access: string; refresh: string } }>
    >('/auth/verify-phone/', { phone_number, otp });
    return resp.data.data;
  },

  async getMe(): Promise<CustomerUser> {
    const resp = await authClient.get<ApiEnvelope<CustomerUser>>('/auth/me/');
    return resp.data.data;
  },

  async getAddresses(): Promise<CustomerAddress[]> {
    const resp = await authClient.get<ApiEnvelope<CustomerAddress[]>>('/customers/addresses/');
    return resp.data.data;
  },

  async createAddress(payload: {
    label: string;
    street_address: string;
    ward_number?: number | null;
    city?: string;
    district?: string;
    is_default?: boolean;
  }): Promise<CustomerAddress> {
    const resp = await authClient.post<ApiEnvelope<CustomerAddress>>(
      '/customers/addresses/',
      payload,
    );
    return resp.data.data;
  },

  async getBookings(): Promise<CustomerBooking[]> {
    const resp = await authClient.get<ApiEnvelope<CustomerBooking[]>>('/bookings/');
    return resp.data.data;
  },

  async createManagedBooking(payload: Record<string, unknown>): Promise<CustomerBooking> {
    const resp = await authClient.post<ApiEnvelope<CustomerBooking>>('/bookings/', payload);
    return resp.data.data;
  },

  async uploadBookingPhoto(bookingId: string, file: File): Promise<void> {
    const fd = new FormData();
    fd.append('file', file);
    fd.append('attachment_type', 'CUSTOMER_PHOTO');
    await authClient.post(`/bookings/${bookingId}/attachments/`, fd, {
      headers: { 'Content-Type': 'multipart/form-data' },
    });
  },

  async getQuotations(bookingId: string): Promise<CustomerQuotation[]> {
    const resp = await authClient.get<ApiEnvelope<CustomerQuotation[]>>(
      `/bookings/${bookingId}/quotations/`,
    );
    return resp.data.data;
  },

  async approveQuotation(bookingId: string, quotationId: string) {
    await authClient.post(`/bookings/${bookingId}/quotations/${quotationId}/approve/`, {});
  },

  async rejectQuotation(bookingId: string, quotationId: string, reason: string) {
    await authClient.post(`/bookings/${bookingId}/quotations/${quotationId}/reject/`, { reason });
  },

  async confirmCompletion(bookingId: string) {
    await authClient.post(`/bookings/${bookingId}/confirm-completion/`, {});
  },

  async rejectWork(bookingId: string, reason: string) {
    await authClient.post(`/bookings/${bookingId}/reject-work/`, { reason });
  },

  async getPaymentConfig(): Promise<PaymentConfig> {
    const resp = await authClient.get<ApiEnvelope<PaymentConfig>>('/payments/config/');
    return resp.data.data;
  },

  async initiatePayment(bookingId: string, payment_method: string) {
    const resp = await authClient.post<ApiEnvelope<{ transaction_reference: string; amount: string }>>(
      `/bookings/${bookingId}/payment/initiate/`,
      { payment_method },
    );
    return resp.data.data;
  },

  async verifyPayment(bookingId: string, payment_method: string, transaction_reference: string) {
    const resp = await authClient.post<ApiEnvelope<unknown>>(
      `/bookings/${bookingId}/payment/verify/`,
      { payment_method, transaction_reference, outcome: 'SUCCESS' },
    );
    return resp.data.data;
  },
};

export function extractApiError(err: unknown): string {
  if (axios.isAxiosError(err)) {
    const payload = err.response?.data as ApiEnvelope<unknown> | undefined;
    if (payload?.error?.message) return payload.error.message;
    if (!err.response) {
      return 'Unable to reach GHARSEWA servers. Please check your connection and try again.';
    }
    return `Server error (${err.response.status}).`;
  }
  return err instanceof Error ? err.message : 'Something went wrong.';
}
