# GHARSEWA — Database Design
*Document version: 2.0 | 2026-12-17 | Managed Services Release*

---

## Database Engine & Financial Precision

- **RDBMS:** PostgreSQL 17 (UUID primary keys, `TimeStampedModel` `created_at` / `updated_at`)
- **Monetary Precision:** All NPR currency columns use `DECIMAL(12, 2)`. Never use floating-point types for money.
- **Immutability:** `Quotation` ("Price Estimate") revisions, `BookingActivityLog`, `TechnicianVerificationLog`, `AdminAuditLog`, and `TechnicianEarning` ledger entries remain auditably preserved.

---

## Entity-Relationship Overview

```mermaid
erDiagram
    users ||--o| customer_profiles : "has"
    users ||--o| technician_profiles : "has"
    users ||--o{ addresses : "owns"
    users ||--o{ device_tokens : "registers"
    users ||--o{ notifications : "receives"
    users ||--o{ admin_audit_logs : "performs"

    technician_profiles ||--o{ technician_services : "offers"
    technician_profiles ||--o{ technician_service_areas : "covers"
    technician_profiles ||--o{ technician_working_schedules : "schedules"
    technician_profiles ||--o{ technician_unavailable_periods : "blocks"
    technician_profiles ||--o{ technician_verification_logs : "audited_by"
    technician_profiles ||--o{ payout_methods : "receives_via"
    technician_profiles ||--o{ weekly_payouts : "paid_by"
    technician_profiles ||--o{ technician_earnings : "earns"

    service_categories ||--o{ services : "contains"
    services ||--o{ technician_services : "offered_via"

    bookings }o--|| users : "customer"
    bookings }o--o| technician_profiles : "assigned_technician"
    bookings }o--o| users : "assigned_support_staff"
    bookings }o--|| services : "for_service"
    bookings }o--|| addresses : "at_address"
    bookings ||--o{ booking_activity_logs : "tracked_by"
    bookings ||--o{ booking_attachments : "has_photos"
    bookings ||--o{ quotations : "estimated_via"
    bookings ||--o| reviews : "rated_by"
    bookings ||--o{ complaints : "reported_via"
    bookings ||--o| payments : "settled_by"
    payments ||--o| technician_earnings : "generates"
    weekly_payouts ||--o{ technician_earnings : "batches"
```

---

## Core Tables & Managed Services Additions

### `platform_configuration` (`admin_ops`)
Runtime singleton config row (`config_key = "default"`):
- `active_business_model`: `MANAGED` (default), `DIRECT`, `HYBRID`
- `commission_rate_percent`: `DECIMAL(5, 2)` default `5.00`
- `commission_basis`: `FULL_AMOUNT` (default) or `LABOUR_ONLY`
- `payout_day_of_week`: default `MONDAY`
- `support_phone`, `support_whatsapp`: official GHARSEWA Support contact lines (`+9779810742182`)
- `payment_instructions`: TextField for configurable customer payment instructions
- `payment_qr_image`: ImageField (`upload_to="platform/payment_qr/"`) exposed publicly as `payment_qr_url` on `GET /api/v1/config/`
- `updated_by_id`: FK -> `users`

### `users` (`accounts`)
- `phone_number` (UNIQUE E.164 `+977...`), `email` (nullable UNIQUE), `role` (`CUSTOMER`, `TECHNICIAN`, `CUSTOMER_SUPPORT`, `ADMIN`), `phone_verified`, `profile_photo`, `is_active`

### `technician_working_schedules` & `technician_unavailable_periods` (`technicians`)
- `technician_working_schedules`: unique `(technician_id, day_of_week 0..6)`, `is_working`, `start_time`, `end_time`
- `technician_unavailable_periods`: `start_datetime`, `end_datetime`, `reason`

### `bookings` (`bookings`)
Key Managed & Direct columns:
- `business_model`: `MANAGED` / `DIRECT` (snapshot at creation so historical records never break when platform mode switches)
- `source_channel`: `APP`, `WEB`, `PHONE`, `WHATSAPP`, `SUPPORT_CREATED`
- `assigned_support_staff_id`: FK -> `users` (Support ownership claim lock)
- `technician_id`: nullable FK -> `technician_profiles` (assigned by Support in `MANAGED`, selected at creation in `DIRECT`)
- `booking_type`: `QUOTE_REQUIRED`, `INSPECTION_FIRST`
- `problem_name`, `description`, `customer_notes`, `location_landmark`, `urgency` (`LOW`/`NORMAL`/`HIGH`/`URGENT`)
- `service_latitude`, `service_longitude`, `preferred_datetime`, `scheduled_appointment_at`, `inspection_scheduled_at`, `inspection_fee`
- `status`: supports full Managed & Direct state machine (`REQUESTED`, `TECHNICIAN_ASSIGNED`, `TECHNICIAN_ACCEPTED`, `TECHNICIAN_DECLINED`, `ACCEPTED`, `INSPECTION_SCHEDULED`, `INSPECTION_COMPLETED`, `ESTIMATE_RECEIVED`, `QUOTATION_SENT`, `AWAITING_CUSTOMER_APPROVAL`, `QUOTATION_REJECTED`, `CONFIRMED`, `IN_PROGRESS`, `WORK_SUBMITTED`, `AWAITING_PAYMENT`, `ON_HOLD`, `COMPLETED`, `CANCELLED`, `REJECTED`, `DISPUTED`)
- `previous_status_before_hold`, `hold_reason`: state restoration for `ON_HOLD` -> `resume`
- `final_price`, `technician_completed_at`, `customer_confirmed_at`

### `booking_activity_logs` & `booking_attachments` (`bookings`)
- `booking_activity_logs`: immutable audit trail recording status transitions, Support claims/takeovers, technician assignments/replacements, and WhatsApp/Phone/Internal communication notes. Audit attribution columns distinguish:
  - `decision_maker_id`: FK -> `users` (actual Customer/Technician/Support/Admin who made the decision)
  - `recorded_by_id`: FK -> `users` (Support/Admin/user who recorded the action in GHARSEWA)
  - `communication_channel`: `APP`/`WEB`/`WHATSAPP`/`PHONE`/`IN_PERSON`/`INTERNAL`
  - `decision_timestamp`: nullable DateTimeField
- `booking_attachments`: `CUSTOMER_PHOTO`, `BEFORE_PHOTO`, `AFTER_PHOTO` (`uploaded_by`, `provided_by`, `source_channel`, optional description)

### `quotations` (`quotations`)
- Immutable versioned itemized Price Estimates (`unique (booking_id, version)`)
- `status`: `DRAFT` (pending Support review), `PENDING` (awaiting customer), `APPROVED`, `REJECTED`, `EXPIRED`
- `items` JSON array (`name`, `description`, `quantity`, `unit`, `unit_price`), `labour_cost`, `material_cost`, `additional_cost`, `additional_charge_description`, `total_amount`
- `created_by_id`, `reviewed_by_support_id`, `sent_to_customer_at`, `approved_by_id`, `approval_channel` (`APP`/`WHATSAPP`/`PHONE`), `approval_note`, `is_change_order`, `valid_until`, `customer_response_at`

### `payments`, `payout_methods`, `weekly_payouts` & `technician_earnings` (`payments`)
- `payments`: `booking_id` (unique FK), `amount`, `currency` (`NPR`), `payment_method` (`DEMO`, `CASH`, `ESEWA`, `KHALTI`, `BANK_TRANSFER`), `status` (`PENDING`, `PROCESSING`, `PAID`, `FAILED`, `CANCELLED`, `REFUNDED`, `PARTIALLY_REFUNDED`), `is_demo` boolean, `transaction_reference` (HMAC-signed `DEMO-...` in dev demo mode; optional UTR/ref for manual confirmation), `receipt_image` (nullable ImageField `upload_to="payments/receipts/"`, exposed as `receipt_url` and masked to `None` for `TECHNICIAN`), `idempotency_key`, `provider_payload`, `refunded_amount`, `paid_at`
- `payout_methods`: `technician_id`, `method_type` (`BANK_TRANSFER`, `ESEWA`, `KHALTI`), `account_holder_name`, `account_number`, `wallet_number`, `bank_name`, `branch_name`, `is_default`, `is_active`
- `weekly_payouts`: `payout_reference` (unique), `technician_id`, `period_start`, `period_end` (Mon–Sun), `gross_amount`, `commission_amount`, `net_payout_amount`, `status` (`PENDING`, `PROCESSING`, `PAID`, `FAILED`), `authorized_by_id`, `payout_method_snapshot`, `transaction_reference`, `paid_at`, `failure_reason`
- `technician_earnings`: per-booking ledger (`booking_id` unique, `payment_id`, `technician_id`, `payout_id`, `gross_amount`, `commission_eligible_amount`, `commission_rate_percent`, `commission_basis`, `commission_amount`, `net_earning_amount`, `status` `PENDING`/`PAYOUT_PROCESSING`/`PAID_OUT`/`REVERSED`)

### `admin_audit_logs` (`admin_ops`)
Immutable platform audit log capturing configuration updates, Support user provisioning, user suspension/reactivation, catalog mutations, review moderation, and payout authorizations.
