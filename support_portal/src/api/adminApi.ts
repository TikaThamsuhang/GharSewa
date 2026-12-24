import type {
  AdminAuditLog,
  AdminFinancialSummary,
  AdminQuotation,
  AdminReview,
  AdminTechnician,
  AdminUser,
  Booking,
  BookingActivityLog,
  Complaint,
  EligibleTechnician,
  OperationalStats,
  PaymentRecord,
  PlatformConfigAdmin,
  PublicPlatformConfig,
  ServiceCategory,
  ServiceItem,
  SupportDashboardCounts,
  SupportNotificationItem,
  TechnicianAssignmentHistory,
  TechnicianPayoutBatch,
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
  getBookings: async (params?: {
    status?: string;
    booking_type?: string;
    business_model?: string;
    source_channel?: string;
    assigned_to_me?: boolean;
    unassigned_support?: boolean;
  }) => {
    const resp = await apiClient.get('/bookings/', { params });
    return resp.data.data as Booking[];
  },
  getBookingDetail: async (id: string) => {
    const resp = await apiClient.get(`/bookings/${id}/`);
    return resp.data.data as Booking;
  },
  getBookingHistory: async (id: string) => {
    const resp = await apiClient.get(`/bookings/${id}/history/`);
    return resp.data.data as BookingActivityLog[];
  },
  getBookingQuotations: async (id: string) => {
    const resp = await apiClient.get(`/bookings/${id}/quotations/`);
    return resp.data.data as AdminQuotation[];
  },
  getSupportDashboard: async () => {
    const resp = await apiClient.get('/bookings/support-dashboard/');
    return resp.data.data as SupportDashboardCounts;
  },
  supportCreateBooking: async (payload: Record<string, unknown>) => {
    const resp = await apiClient.post('/bookings/support-create/', payload);
    return resp.data.data as Booking;
  },
  supportUpdateBooking: async (id: string, payload: Record<string, unknown>) => {
    const resp = await apiClient.patch(`/bookings/${id}/support-edit/`, payload);
    return resp.data.data as Booking;
  },
  supportClaimBooking: async (id: string, payload: { release?: boolean; takeover?: boolean; note?: string }) => {
    const resp = await apiClient.post(`/bookings/${id}/claim/`, payload);
    return resp.data.data as Booking;
  },
  supportLogCommunication: async (
    id: string,
    payload: { channel: string; party: string; summary: string; notes?: string },
  ) => {
    const resp = await apiClient.post(`/bookings/${id}/support-note/`, payload);
    return resp.data.data as BookingActivityLog;
  },
  getEligibleTechnicians: async (id: string) => {
    const resp = await apiClient.get(`/bookings/${id}/eligible-technicians/`);
    return resp.data.data as EligibleTechnician[];
  },
  assignTechnician: async (
    id: string,
    payload: { technician_id: string; note?: string; replacement_reason?: string },
  ) => {
    const resp = await apiClient.post(`/bookings/${id}/assign-technician/`, payload);
    return resp.data.data as Booking;
  },
  getAssignmentHistory: async (id: string) => {
    const resp = await apiClient.get(`/bookings/${id}/assignments/`);
    return resp.data.data as TechnicianAssignmentHistory[];
  },
  recordTechAccept: async (id: string, note = '', channel = 'WHATSAPP') => {
    const resp = await apiClient.post(`/bookings/${id}/accept/`, { note, channel });
    return resp.data.data as Booking;
  },
  recordTechDecline: async (id: string, reason = '', channel = 'WHATSAPP') => {
    const resp = await apiClient.post(`/bookings/${id}/reject/`, { reason, channel });
    return resp.data.data as Booking;
  },
  scheduleInspection: async (id: string, inspection_scheduled_at: string, note = '') => {
    const resp = await apiClient.post(`/bookings/${id}/schedule-inspection/`, {
      inspection_scheduled_at,
      note,
    });
    return resp.data.data as Booking;
  },
  completeInspection: async (id: string, inspection_notes = '') => {
    const resp = await apiClient.post(`/bookings/${id}/complete-inspection/`, {
      inspection_notes,
    });
    return resp.data.data as Booking;
  },
  createPriceEstimate: async (id: string, payload: Record<string, unknown>) => {
    const resp = await apiClient.post(`/bookings/${id}/quotations/`, payload);
    return resp.data.data as AdminQuotation;
  },
  sendPriceEstimate: async (bookingId: string, quotationId: string) => {
    const resp = await apiClient.post(`/bookings/${bookingId}/quotations/${quotationId}/send/`, {});
    return resp.data.data as AdminQuotation;
  },
  recordQuotationApproval: async (
    bookingId: string,
    quotationId: string,
    approval_channel: 'APP' | 'WHATSAPP' | 'PHONE',
    approval_note = '',
  ) => {
    const resp = await apiClient.post(`/bookings/${bookingId}/quotations/${quotationId}/approve/`, {
      approval_channel,
      approval_note,
    });
    return resp.data.data as AdminQuotation;
  },
  recordQuotationRejection: async (
    bookingId: string,
    quotationId: string,
    reason: string,
    approval_channel: 'APP' | 'WHATSAPP' | 'PHONE',
  ) => {
    const resp = await apiClient.post(`/bookings/${bookingId}/quotations/${quotationId}/reject/`, {
      reason,
      approval_channel,
    });
    return resp.data.data as AdminQuotation;
  },
  confirmAppointment: async (id: string, scheduled_appointment_at: string, note = '') => {
    const resp = await apiClient.post(`/bookings/${id}/confirm-appointment/`, {
      scheduled_appointment_at,
      note,
    });
    return resp.data.data as Booking;
  },
  confirmWorkCompletion: async (id: string, note = '', channel = 'WHATSAPP') => {
    const resp = await apiClient.post(`/bookings/${id}/confirm-completion/`, { note, channel });
    return resp.data.data as Booking;
  },
  startWork: async (id: string, note = '', channel = 'WHATSAPP') => {
    const resp = await apiClient.post(`/bookings/${id}/start/`, { note, channel });
    return resp.data.data as Booking;
  },
  completeWork: async (id: string, note = '', channel = 'WHATSAPP') => {
    const resp = await apiClient.post(`/bookings/${id}/complete/`, { note, channel });
    return resp.data.data as Booking;
  },
  uploadBookingAttachment: async (
    bookingId: string,
    file: File,
    attachmentType: 'CUSTOMER_PHOTO' | 'BEFORE_PHOTO' | 'AFTER_PHOTO',
    sourceChannel: 'WHATSAPP' | 'PHONE' | 'IN_PERSON' | 'APP' | 'WEB' = 'WHATSAPP',
    description = '',
  ) => {
    const fd = new FormData();
    fd.append('file', file);
    fd.append('attachment_type', attachmentType);
    fd.append('source_channel', sourceChannel);
    if (description.trim()) {
      fd.append('description', description.trim());
    }
    const resp = await apiClient.post(`/bookings/${bookingId}/attachments/`, fd);
    return resp.data.data;
  },
  confirmManualPayment: async (
    bookingId: string,
    payload: {
      payment_method: 'ESEWA' | 'KHALTI' | 'BANK_TRANSFER' | 'CASH';
      channel: 'WHATSAPP' | 'PHONE' | 'IN_PERSON' | 'APP' | 'INTERNAL';
      transaction_reference?: string;
      notes?: string;
      receipt_image?: File | null;
      idempotency_key?: string;
    },
  ) => {
    const fd = new FormData();
    fd.append('payment_method', payload.payment_method);
    fd.append('channel', payload.channel);
    if (payload.transaction_reference?.trim()) {
      fd.append('transaction_reference', payload.transaction_reference.trim());
    }
    if (payload.notes?.trim()) {
      fd.append('notes', payload.notes.trim());
    }
    if (payload.receipt_image) {
      fd.append('receipt_image', payload.receipt_image);
    }
    if (payload.idempotency_key?.trim()) {
      fd.append('idempotency_key', payload.idempotency_key.trim());
    }
    const resp = await apiClient.post(`/bookings/${bookingId}/payment/confirm-manual/`, fd);
    return resp.data.data;
  },
  rejectWork: async (id: string, reason: string) => {
    const resp = await apiClient.post(`/bookings/${id}/reject-work/`, { reason });
    return resp.data.data as Booking;
  },
  holdBooking: async (id: string, reason: string) => {
    const resp = await apiClient.post(`/bookings/${id}/hold/`, { reason });
    return resp.data.data as Booking;
  },
  resumeBooking: async (id: string, note = '') => {
    const resp = await apiClient.post(`/bookings/${id}/resume/`, { note });
    return resp.data.data as Booking;
  },
  cancelBooking: async (id: string, reason: string) => {
    const resp = await apiClient.post(`/bookings/${id}/cancel/`, { reason });
    return resp.data.data as Booking;
  },
  disputeBooking: async (id: string, reason: string) => {
    const resp = await apiClient.post(`/bookings/${id}/dispute/`, { reason });
    return resp.data.data as Booking;
  },
  submitComplaintForBooking: async (bookingId: string, subject: string, description: string) => {
    const resp = await apiClient.post(`/bookings/${bookingId}/complaint/`, { subject, description });
    return resp.data.data as Complaint;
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

  // Admin Platform Config, Support Staff & Financials/Payouts
  getPlatformConfig: async () => {
    const resp = await apiClient.get('/admin/config/');
    return resp.data.data as PlatformConfigAdmin;
  },
  updatePlatformConfig: async (payload: Partial<PlatformConfigAdmin>) => {
    const resp = await apiClient.patch('/admin/config/', payload);
    return resp.data.data as PlatformConfigAdmin;
  },
  createSupportUser: async (payload: {
    phone_number: string;
    password: string;
    first_name: string;
    last_name?: string;
    email?: string;
  }) => {
    const resp = await apiClient.post('/admin/support-users/', payload);
    return resp.data.data as AdminUser;
  },
  getFinancialSummary: async () => {
    const resp = await apiClient.get('/payments/admin/financial-summary/');
    return resp.data.data as AdminFinancialSummary;
  },
  getAdminPayouts: async (status?: string) => {
    const resp = await apiClient.get('/payments/admin/payouts/', {
      params: status ? { status } : undefined,
    });
    return resp.data.data as TechnicianPayoutBatch[];
  },
  generateWeeklyPayouts: async (include_current_week = false) => {
    const resp = await apiClient.post('/payments/admin/payouts/', { include_current_week });
    return resp.data.data as TechnicianPayoutBatch[];
  },
  processPayout: async (id: string, notes = '') => {
    const resp = await apiClient.post(`/payments/admin/payouts/${id}/process/`, { notes });
    return resp.data.data as TechnicianPayoutBatch;
  },
  markPayoutPaid: async (id: string, transaction_reference: string, notes = '') => {
    const resp = await apiClient.post(`/payments/admin/payouts/${id}/mark-paid/`, {
      transaction_reference,
      notes,
    });
    return resp.data.data as TechnicianPayoutBatch;
  },
  markPayoutFailed: async (id: string, failure_reason: string) => {
    const resp = await apiClient.post(`/payments/admin/payouts/${id}/mark-failed/`, {
      failure_reason,
    });
    return resp.data.data as TechnicianPayoutBatch;
  },
  refundPayment: async (bookingId: string, reason: string, refund_reference = '') => {
    const resp = await apiClient.post(`/bookings/${bookingId}/payment/refund/`, {
      reason,
      refund_reference,
    });
    return resp.data.data;
  },
  getPublicServices: async () => {
    const resp = await apiClient.get('/services/', { params: { page_size: 100 } });
    return resp.data.data as ServiceItem[];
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

  // Complaints & Notifications
  getPublicConfig: async () => {
    const resp = await apiClient.get('/config/');
    return resp.data.data as PublicPlatformConfig;
  },
  getNotifications: async () => {
    const resp = await apiClient.get('/notifications/');
    return resp.data.data as SupportNotificationItem[];
  },
  markNotificationRead: async (id: string) => {
    await apiClient.post(`/notifications/${id}/read/`, {});
  },
  markAllNotificationsRead: async () => {
    await apiClient.post('/notifications/read-all/', {});
  },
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
