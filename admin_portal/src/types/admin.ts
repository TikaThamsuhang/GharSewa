export interface AdminUser {
  id: string;
  phone_number: string;
  email: string | null;
  first_name: string;
  last_name: string;
  full_name: string;
  role: 'CUSTOMER' | 'TECHNICIAN' | 'ADMIN';
  phone_verified: boolean;
  is_active: boolean;
  is_staff?: boolean;
  last_login?: string | null;
  created_at: string;
}

export interface OperationalStats {
  users: {
    total: number;
    customers: number;
    technicians: number;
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

export interface Booking {
  id: string;
  booking_type: 'QUOTE_REQUIRED' | 'INSPECTION_FIRST';
  fulfillment_mode: string;
  status: string;
  customer_name: string;
  customer_phone: string;
  technician_name: string;
  technician_verified: boolean;
  service_name: string;
  address: BookingAddress;
  description: string;
  preferred_datetime: string;
  direct_agreed_price: string | null;
  direct_agreement_description: string;
  final_price: string | null;
  dispute_reason: string;
  resolution_note: string;
  cancellation_reason: string;
  created_at: string;
}

export interface BookingActivityLog {
  id: string;
  actor_name: string | null;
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
  labour_cost: string;
  material_cost: string;
  additional_cost: string;
  total_amount: string;
  description: string;
  valid_until: string;
  status: string;
  rejection_reason: string;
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
  transaction_reference: string;
  notes: string;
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
