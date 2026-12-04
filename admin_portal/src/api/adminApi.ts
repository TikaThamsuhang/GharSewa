import type {
  AdminAuditLog,
  AdminQuotation,
  AdminReview,
  AdminTechnician,
  AdminUser,
  Booking,
  BookingActivityLog,
  Complaint,
  OperationalStats,
  PaymentRecord,
  ServiceCategory,
  ServiceItem,
  VerificationLog,
} from '../types/admin';
import { apiClient } from './client';

export const adminApi = {
  // Auth
  login: async (phone_number: string, password: string) => {
    const resp = await apiClient.post('/auth/login/', { phone_number, password });
    return resp.data.data as {
      user: AdminUser;
      tokens: { access: string; refresh: string };
    };
  },
  me: async () => {
    const resp = await apiClient.get('/auth/me/');
    return resp.data.data as AdminUser;
  },
  logout: async (refresh: string) => {
    await apiClient.post('/auth/logout/', { refresh });
  },

  // Stats
  getStats: async () => {
    const resp = await apiClient.get('/admin/stats/');
    return resp.data.data as OperationalStats;
  },

  // Users
  getUsers: async (params?: { role?: string; is_active?: string; search?: string }) => {
    const resp = await apiClient.get('/admin/users/', { params });
    return resp.data.data as AdminUser[];
  },
  toggleUserActive: async (id: string, is_active: boolean, reason: string) => {
    const resp = await apiClient.post(`/admin/users/${id}/toggle-active/`, { is_active, reason });
    return resp.data.data as AdminUser;
  },

  // Technicians & Verification
  getTechnicians: async (params?: { verification_status?: string; search?: string }) => {
    const resp = await apiClient.get('/admin/technicians/', { params });
    return resp.data.data as AdminTechnician[];
  },
  verifyDecision: async (id: string, status: 'VERIFIED' | 'REJECTED' | 'SUSPENDED', reason: string) => {
    const resp = await apiClient.post(`/technicians/${id}/verification-decision/`, { status, reason });
    return resp.data.data as AdminTechnician;
  },
  fetchIdDocumentBlob: async (id: string) => {
    const resp = await apiClient.get(`/technicians/${id}/id-document/`, { responseType: 'blob' });
    return resp.data as Blob;
  },

  // Catalog
  getCategories: async () => {
    const resp = await apiClient.get('/admin/categories/');
    return resp.data.data as ServiceCategory[];
  },
  createCategory: async (payload: { name: string; description: string; display_order: number; is_active: boolean }) => {
    const resp = await apiClient.post('/admin/categories/', payload);
    return resp.data.data as ServiceCategory;
  },
  updateCategory: async (id: string, payload: Partial<{ name: string; description: string; display_order: number; is_active: boolean }>) => {
    const resp = await apiClient.patch(`/admin/categories/${id}/`, payload);
    return resp.data.data as ServiceCategory;
  },
  getServices: async (params?: { category_id?: string; search?: string }) => {
    const resp = await apiClient.get('/admin/services/', { params });
    return resp.data.data as ServiceItem[];
  },
  createService: async (payload: { category_id: string; name: string; description: string; is_active: boolean }) => {
    const resp = await apiClient.post('/admin/services/', payload);
    return resp.data.data as ServiceItem;
  },
  updateService: async (id: string, payload: Partial<{ category_id: string; name: string; description: string; is_active: boolean }>) => {
    const resp = await apiClient.patch(`/admin/services/${id}/`, payload);
    return resp.data.data as ServiceItem;
  },

  // Bookings & Disputes
  getBookings: async (params?: { status?: string; booking_type?: string }) => {
    const resp = await apiClient.get('/bookings/', { params });
    return resp.data.data as Booking[];
  },
  getBookingHistory: async (id: string) => {
    const resp = await apiClient.get(`/bookings/${id}/history/`);
    return resp.data.data as BookingActivityLog[];
  },
  resolveDispute: async (id: string, status: 'COMPLETED' | 'CANCELLED', reason: string) => {
    const resp = await apiClient.post(`/bookings/${id}/resolve-dispute/`, { status, reason });
    return resp.data.data as Booking;
  },
  confirmCashPayment: async (bookingId: string, notes: string, idempotencyKey: string) => {
    const resp = await apiClient.post(`/bookings/${bookingId}/payment/confirm-cash/`, {
      notes,
      idempotency_key: idempotencyKey,
    });
    return resp.data.data as PaymentRecord;
  },

  // Quotations & Payments
  getQuotations: async (params?: { status?: string }) => {
    const resp = await apiClient.get('/admin/quotations/', { params });
    return resp.data.data as AdminQuotation[];
  },
  getPayments: async () => {
    const resp = await apiClient.get('/payments/');
    return resp.data.data as PaymentRecord[];
  },

  // Complaints
  getComplaints: async () => {
    const resp = await apiClient.get('/complaints/');
    return resp.data.data as Complaint[];
  },
  resolveComplaint: async (id: string, status: 'IN_REVIEW' | 'RESOLVED' | 'CLOSED', resolution_note: string) => {
    const resp = await apiClient.post(`/complaints/${id}/resolve/`, { status, resolution_note });
    return resp.data.data as Complaint;
  },

  // Reviews & Audit Logs
  getReviews: async () => {
    const resp = await apiClient.get('/admin/reviews/');
    return resp.data.data as AdminReview[];
  },
  toggleReviewVisibility: async (id: string, is_visible: boolean, reason: string) => {
    const resp = await apiClient.post(`/admin/reviews/${id}/toggle-visibility/`, { is_visible, reason });
    return resp.data.data as AdminReview;
  },
  getAuditLogs: async () => {
    const resp = await apiClient.get('/admin/audit-logs/');
    return resp.data.data as AdminAuditLog[];
  },
  getVerificationLogs: async () => {
    const resp = await apiClient.get('/admin/verification-logs/');
    return resp.data.data as VerificationLog[];
  },
};
