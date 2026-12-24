export interface AdminUser {
  id: string;
  phone_number: string;
  email: string | null;
  first_name: string;
  last_name: string;
  full_name: string;
  role: 'CUSTOMER' | 'TECHNICIAN' | 'CUSTOMER_SUPPORT' | 'ADMIN';
  phone_verified: boolean;
  is_active: boolean;
  is_staff?: boolean;
  last_login?: string | null;
  created_at: string;
}

export interface AdminFinancialSummary {
  total_customer_payments_npr: string;
  total_refunds_npr: string;
  total_eligible_revenue_npr: string;
  total_gharsewa_commission_npr: string;
  technician_gross_earnings_npr: string;
  pending_or_held_earnings_npr: string;
  available_technician_balances_npr: string;
  payouts: {
    pending_count: number;
    pending_npr: string;
    processing_count: number;
    processing_npr: string;
    paid_count: number;
    paid_npr: string;
    failed_count: number;
    failed_npr: string;
  };
}

export interface OperationalStats {
  business_model?: 'MANAGED' | 'DIRECT' | 'HYBRID';
  commission_rate_percent?: string;
  commission_basis?: 'FULL_AMOUNT' | 'LABOUR_ONLY';
  users: {
    total: number;
    customers: number;
    technicians: number;
    support_staff?: number;
    suspended: number;
  };
  technicians: {
    total: number;
    pending_verification: number;
    verified: number;
    rejected: number;
    suspended: number;
  };
  bookings: {
    total: number;
    requested: number;
    active: number;
    completed: number;
    disputed: number;
    cancelled: number;
  };
  complaints: {
    total: number;
    open: number;
    in_review: number;
    resolved: number;
  };
  payments: {
    paid_count: number;
    total_confirmed_npr: string;
  };
  financial?: AdminFinancialSummary;
}

export interface PlatformConfigAdmin {
  active_business_model: 'MANAGED' | 'DIRECT' | 'HYBRID';
  commission_rate_percent: string;
  commission_basis: 'FULL_AMOUNT' | 'LABOUR_ONLY';
  payout_day_of_week: number;
  support_phone: string;
  support_whatsapp: string;
  updated_by_name?: string | null;
  updated_at?: string;
}

export interface SupportDashboardCounts {
  requested: number;
  technician_assigned: number;
  technician_declined: number;
  estimate_received: number;
  awaiting_customer_approval: number;
  in_progress: number;
  work_submitted: number;
  awaiting_payment: number;
  on_hold: number;
  disputed: number;
  completed: number;
  my_assigned?: number;
  unassigned_support?: number;
  open_complaints: number;
}

export interface EligibleTechnician {
  id: string;
  full_name: string;
  phone_number: string;
  average_rating: string;
  total_reviews: number;
  years_experience: number;
  eligible: boolean;
  reasons: string[];
  active_job_count: number;
  service_areas: string[];
  services?: string[];
  is_available?: boolean;
  matches_service?: boolean;
}

export interface TechnicianAssignmentHistory {
  id: string;
  technician_id: string;
  technician_name: string;
  technician_phone: string;
  assigned_by_name: string | null;
  status: string;
  is_current: boolean;
  assignment_note: string;
  decline_reason: string;
  replacement_reason: string;
  responded_at: string | null;
  created_at: string;
}

export interface TechnicianPayoutBatch {
  id: string;
  technician_id: string;
  technician_name: string;
  technician_phone: string;
  method_snapshot: Record<string, string>;
  period_start: string;
  period_end: string;
  currency: string;
  gross_earnings: string;
  commission_total: string;
  adjustments_amount: string;
  net_payable_amount: string;
  status: 'PENDING' | 'PROCESSING' | 'PAID' | 'FAILED';
  transaction_reference: string;
  failure_reason: string;
  notes: string;
  processed_by_name: string | null;
  processed_at: string | null;
  paid_at: string | null;
  created_at: string;
}

export interface TechnicianServiceOffering {
  id: string;
  service_id: string;
  service_name: string;
  category_name: string;
  min_price: string | null;
  max_price: string | null;
  is_active: boolean;
}

export interface TechnicianArea {
  id: string;
  city: string;
  district: string;
  ward_number: number | null;
  is_active: boolean;
}

export interface AdminTechnician {
  id: string;
  user_id: string;
  phone_number: string;
  email: string | null;
  full_name: string;
  user_is_active: boolean;
  bio: string;
  years_experience: number;
  verification_status: 'PENDING_VERIFICATION' | 'VERIFIED' | 'REJECTED' | 'SUSPENDED';
  verification_note: string;
  is_verified: boolean;
  id_document_type: string;
  id_document_number: string;
  has_id_document: boolean;
  is_available: boolean;
  average_rating: string;
  total_reviews: number;
  verified_at: string | null;
  services: TechnicianServiceOffering[];
  service_areas: TechnicianArea[];
  created_at: string;
}

export interface ServiceCategory {
  id: string;
  name: string;
  slug: string;
  description: string;
  display_order: number;
  is_active: boolean;
  services_count: number;
  created_at: string;
}

export interface ServiceItem {
  id: string;
  category_id: string;
  category_name: string;
  name: string;
  slug: string;
  description: string;
  is_active: boolean;
  created_at: string;
}

export interface BookingAddress {
  id: string;
  label: string;
  street_address: string;
  ward_number: number | null;
  city: string;
  district: string;
  province: string;
}

export interface BookingAttachmentItem {
  id: string;
  uploaded_by_name: string | null;
  provided_by_name?: string | null;
  provided_by_role?: string | null;
  source_channel?: string;
  file: string;
  attachment_type: 'CUSTOMER_PHOTO' | 'BEFORE_PHOTO' | 'AFTER_PHOTO';
  description: string;
  created_at: string;
}

export interface BookingPaymentSummary {
  id: string;
  amount: string;
  currency: string;
  payment_method: string;
  status: string;
  transaction_reference: string;
  is_demo: boolean;
  failure_reason: string;
  receipt_url?: string | null;
  paid_at: string | null;
}

export interface Booking {
  id: string;
  booking_type: 'QUOTE_REQUIRED' | 'INSPECTION_FIRST';
  business_model?: 'MANAGED' | 'DIRECT' | 'HYBRID';
  fulfillment_mode: string;
  source_channel?: 'APP' | 'WHATSAPP' | 'PHONE' | 'SUPPORT_CREATED';
  status: string;
  customer_name: string;
  customer_phone: string;
  technician_id?: string | null;
  technician_name: string;
  technician_phone?: string;
  technician_verified: boolean;
  assigned_support_id?: string | null;
  assigned_support_name?: string | null;
  current_assignment_status?: string;
  service_id?: string;
  service_name: string;
  problem_name?: string;
  urgency?: 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT';
  address: BookingAddress;
  description: string;
  customer_notes?: string;
  location_landmark?: string;
  service_latitude?: string | null;
  service_longitude?: string | null;
  preferred_datetime: string | null;
  scheduled_appointment_at?: string | null;
  appointment_confirmed_at?: string | null;
  inspection_fee?: string | null;
  inspection_fee_approved_at?: string | null;
  inspection_scheduled_at?: string | null;
  inspection_completed_at?: string | null;
  inspection_notes?: string;
  on_hold_reason?: string;
  direct_agreed_price: string | null;
  direct_agreement_description: string;
  final_price: string | null;
  dispute_reason: string;
  resolution_note: string;
  cancellation_reason: string;
  attachments?: BookingAttachmentItem[];
  payment_summary?: BookingPaymentSummary | null;
  created_at: string;
}

export interface BookingActivityLog {
  id: string;
  actor_name: string | null;
  decision_maker_name?: string | null;
  decision_maker_role?: string | null;
  recorded_by_name?: string | null;
  communication_channel?: string;
  decision_timestamp?: string | null;
  action: string;
  from_status: string;
  to_status: string;
  note: string;
  created_at: string;
}

export interface AdminQuotation {
  id: string;
  booking_id: string;
  booking_status: string;
  service_name: string;
  customer_name: string;
  technician_name: string;
  version: number;
  is_change_order?: boolean;
  labour_cost: string;
  material_cost: string;
  additional_cost: string;
  additional_charge_description?: string;
  total_amount: string;
  items?: Array<{
    name: string;
    description?: string;
    quantity: number;
    unit?: string;
    unit_price: string;
    total: string;
  }>;
  description: string;
  terms_and_conditions?: string;
  valid_until: string;
  status: string;
  approval_channel?: string;
  rejection_reason: string;
  sent_to_customer_at?: string | null;
  customer_response_at: string | null;
  created_at: string;
}

export interface Complaint {
  id: string;
  booking_id: string;
  submitted_by_name: string;
  subject: string;
  description: string;
  status: 'OPEN' | 'IN_REVIEW' | 'RESOLVED' | 'CLOSED';
  resolution_note: string;
  resolved_at: string | null;
  created_at: string;
}

export interface PaymentRecord {
  id: string;
  booking_id: string;
  service_name: string;
  amount: string;
  currency: string;
  payment_method: string;
  status: string;
  is_demo?: boolean;
  transaction_reference: string;
  notes: string;
  receipt_url?: string | null;
  paid_at: string | null;
  created_at: string;
}

export interface AdminReview {
  id: string;
  booking_id: string;
  service_name: string;
  customer_name: string;
  technician_name: string;
  rating: number;
  comment: string;
  is_visible: boolean;
  created_at: string;
}

export interface AdminAuditLog {
  id: string;
  actor_name: string | null;
  action: string;
  target_type: string;
  target_id: string;
  summary: string;
  created_at: string;
}

export interface SupportNotificationItem {
  id: string;
  title: string;
  body: string;
  notification_type: string;
  reference_id: string | null;
  reference_type: string;
  is_read: boolean;
  read_at: string | null;
  created_at: string;
}

export interface PublicPlatformConfig {
  active_business_model: 'MANAGED' | 'DIRECT' | 'HYBRID';
  demo_mode_enabled: boolean;
  support_phone: string;
  support_whatsapp: string;
  payment_instructions?: string;
  payment_qr_url?: string | null;
  payout_day_of_week?: string;
}

export interface VerificationLog {
  id: string;
  technician_id: string;
  technician_name: string;
  actor_name: string | null;
  action: string;
  from_status: string;
  to_status: string;
  reason: string;
  created_at: string;
}
