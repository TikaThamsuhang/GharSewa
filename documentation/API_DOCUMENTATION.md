# GHARSEWA — API Documentation (v1)
*Document version: 2.0 | 2026-12-17 | Managed Services + Preserved Direct Mode*

---

## Base URL

```
Development: http://127.0.0.1:8000/api/v1/   (Android emulator: http://10.0.2.2:8000/api/v1/)
Swagger UI:  http://127.0.0.1:8000/api/v1/docs/
OpenAPI:     http://127.0.0.1:8000/api/v1/schema/
```

---

## Standard Response Format

All REST responses follow a consistent JSON envelope (`common/exceptions.py`, `common/responses.py`).

### Success
```json
{
  "success": true,
  "message": "Optional human-readable message.",
  "data": { }
}
```

### Error
```json
{
  "success": false,
  "error": {
    "code": "ERROR_CODE",
    "message": "Human-readable error message.",
    "field": "field_name_if_applicable"
  }
}
```

> **Concurrency conflict (`409`):** Support mutation endpoints return `SUPPORT_OWNERSHIP_CONFLICT` (`409`) if another Support officer claimed the booking (`assigned_support_staff_id`), until `POST /bookings/{id}/claim/` (`takeover: true`) is called.

---

## Endpoints

### Platform Configuration & Health

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| GET | `/health/` | Server & database health check | No | ✅ Implemented |
| GET | `/config/` | Active business model (`MANAGED`/`DIRECT`/`HYBRID`), demo payment flag, Support contacts (`+9779810742182`), `payment_instructions`, `payment_qr_url` & payout day | No | ✅ Implemented |

### Authentication (`/api/v1/auth/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| POST | `/auth/register/` | Register `CUSTOMER` or `TECHNICIAN` and issue phone OTP | No | ✅ Implemented |
| POST | `/auth/verify-phone/` | Verify 6-digit phone OTP and return JWT tokens | No | ✅ Implemented |
| POST | `/auth/resend-otp/` | Resend phone OTP (60s cooldown) | No | ✅ Implemented |
| POST | `/auth/login/` | Authenticate with `+977` phone + password | No | ✅ Implemented |
| POST | `/auth/token/refresh/` | Rotate JWT access/refresh tokens | No | ✅ Implemented |
| POST | `/auth/logout/` | Blacklist refresh token | Yes | ✅ Implemented |
| GET / PATCH | `/auth/me/` | View/update basic profile & upload circularly cropped `profile_photo` | Yes | ✅ Implemented |
| POST | `/auth/password/change/` | Change current password | Yes | ✅ Implemented |
| POST | `/auth/device-token/` | Register/update FCM device token (`FIREBASE_CREDENTIALS_PATH` planned for live push) | Yes | ✅ Implemented |

### Customers (`/api/v1/customers/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| GET / PATCH | `/customers/profile/` | Get or update Customer profile | Customer | ✅ Implemented |
| GET / POST | `/customers/addresses/` | List or create Customer addresses | Customer | ✅ Implemented |
| GET / PATCH / DELETE | `/customers/addresses/{id}/` | Retrieve, update, or soft-delete address | Customer | ✅ Implemented |

### Services & Aggregate Availability (`/api/v1/services/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| GET | `/services/categories/` | List active service categories | No | ✅ Implemented |
| GET | `/services/categories/{slug}/` | Get category detail + active services | No | ✅ Implemented |
| GET | `/services/` | List/search active services | No | ✅ Implemented |
| GET | `/services/{id}/` | Get service detail | No | ✅ Implemented |
| GET | `/services/{id}/availability/` | Aggregate Managed availability (`AVAILABLE` / `LIMITED` / `UNAVAILABLE`) | No | ✅ Implemented |

### Technicians (`/api/v1/technicians/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| GET / PATCH | `/technicians/profile/` | Manage own bio, experience, and manual availability | Technician | ✅ Implemented |
| POST | `/technicians/verification/` | Upload/resubmit citizenship/NID ID document (private storage) | Technician | ✅ Implemented |
| GET | `/technicians/verification/logs/` | View verification audit log history | Technician | ✅ Implemented |
| GET / POST | `/technicians/services/` | List or add offered services (`min_price`/`max_price`) | Technician | ✅ Implemented |
| PATCH / DELETE | `/technicians/services/{id}/` | Update or remove service offering | Technician | ✅ Implemented |
| GET / POST | `/technicians/areas/` | List or add Ghorahi/Dang service areas | Technician | ✅ Implemented |
| DELETE | `/technicians/areas/{id}/` | Remove service area | Technician | ✅ Implemented |
| GET / PUT / PATCH | `/technicians/schedules/` | Manage weekly Mon–Sun working hours (`day_of_week 0..6`) | Technician | ✅ Implemented |
| GET / POST | `/technicians/unavailable-periods/` | List or block leave / unavailable time periods | Technician | ✅ Implemented |
| DELETE | `/technicians/unavailable-periods/{id}/` | Delete leave block | Technician | ✅ Implemented |
| GET | `/technicians/` | List `VERIFIED` technicians (**Direct mode only**; blocked in `MANAGED`) | No | ✅ Implemented (Gated) |
| GET | `/technicians/{id}/public/` | Public verified technician profile (**Direct mode only**) | No | ✅ Implemented (Gated) |
| GET | `/technicians/{id}/reviews/` | Visible reviews for verified technician (**Direct mode only**) | No | ✅ Implemented (Gated) |
| POST | `/technicians/{id}/verification-decision/` | Approve, reject, or suspend technician (`VERIFIED`/`REJECTED`/`SUSPENDED`) | Admin | ✅ Implemented |
| GET | `/technicians/{id}/id-document/` | Download private citizenship/NID file | Admin | ✅ Implemented |

### Bookings & Support Coordination (`/api/v1/bookings/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| POST | `/bookings/` | Create service request (no `technician_id` required in `MANAGED`) | Customer | ✅ Implemented |
| GET | `/bookings/` | List bookings (role-scoped; Support supports `assigned_to_me`, `unassigned_support`, `status`) | Authenticated | ✅ Implemented |
| GET | `/bookings/{id}/` | Get booking detail (anonymized tech identity for Customer in `MANAGED`) | Participant / Support / Admin | ✅ Implemented |
| GET | `/bookings/{id}/history/` | Get immutable booking activity & WhatsApp/Phone communication timeline | Participant / Support / Admin | ✅ Implemented |
| GET | `/bookings/support-dashboard/` | Status queue counts (`requested`, `my_assigned`, `unassigned_support`, `open_complaints`, etc.) | Support / Admin | ✅ Implemented |
| POST | `/bookings/support-create/` | Create booking on behalf of an **already-registered** active `CUSTOMER` (`PHONE`/`WHATSAPP`/`SUPPORT_CREATED`); rejects unregistered numbers with `400 CUSTOMER_NOT_REGISTERED` | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/claim/` | Claim, takeover (`takeover: true`), or release (`release: true`) booking ownership | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/support-note/` | Record structured WhatsApp / Phone / Internal communication log | Support / Admin | ✅ Implemented |
| PATCH | `/bookings/{id}/support-edit/` | Update problem details, landmark, notes, urgency, or inspection fee | Support / Admin | ✅ Implemented |
| GET | `/bookings/{id}/eligible-technicians/` | List verified technicians (`include_unmatched=True`), sorted by eligibility/service/category/workload/rating with mismatch `reasons`, `services`, `is_available`, `matches_service` | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/assign-technician/` | Assign or replace technician (`TECHNICIAN_ASSIGNED`) | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/accept/` | Accept job (assigned Technician or Support recording phone acceptance) | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/reject/` | Decline job with reason (`REJECTED` in `DIRECT` / `TECHNICIAN_DECLINED` in `MANAGED`) | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/schedule-inspection/` | Schedule inspection visit (`INSPECTION_SCHEDULED`) | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/complete-inspection/` | Mark inspection completed (`INSPECTION_COMPLETED`) | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/confirm-appointment/` | Confirm customer & technician appointment (`CONFIRMED`) | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/hold/` | Place booking `ON_HOLD` (preserving previous status) | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/resume/` | Resume booking from `ON_HOLD` | Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/direct-agreement/propose/` | Propose agreed price after inspection | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/direct-agreement/approve/` | Approve proposed agreed price | Customer | ✅ Implemented |
| POST | `/bookings/{id}/start/` | Start work (`CONFIRMED`/`WORK_REJECTED -> IN_PROGRESS`; Support records `decision_maker=technician` in `MANAGED`) | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/complete/` | Submit completed work & photos (`AFTER_PHOTO` required; Support records `decision_maker=technician` in `MANAGED`) | Technician / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/confirm-completion/` | Confirm work -> `AWAITING_PAYMENT` (Customer or Support recording customer decision) | Customer / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/cancel/` | Cancel booking with reason | Participant / Support / Admin | ✅ Implemented |
| POST | `/bookings/{id}/dispute/` | Escalate booking to `DISPUTED` | Participant / Support | ✅ Implemented |
| POST | `/bookings/{id}/resolve-dispute/` | Resolve `DISPUTED` booking (`COMPLETED` or `CANCELLED`) | Admin | ✅ Implemented |
| POST | `/bookings/{id}/attachments/` | Upload `CUSTOMER_PHOTO`, `BEFORE_PHOTO`, or `AFTER_PHOTO` | Participant / Support / Admin | ✅ Implemented |

### Price Estimates / Quotations (`/api/v1/bookings/{booking_id}/quotations/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| POST | `/bookings/{booking_id}/quotations/` | Submit new/revised itemized Price Estimate (`DRAFT` if tech in `MANAGED`, else `PENDING`) | Technician / Support / Admin | ✅ Implemented |
| GET | `/bookings/{booking_id}/quotations/` | List immutable Price Estimate versions (Customers hide `DRAFT`) | Participant / Support / Admin | ✅ Implemented |
| GET | `/bookings/{booking_id}/quotations/{id}/` | Retrieve specific estimate version | Participant / Support / Admin | ✅ Implemented |
| POST | `/bookings/{booking_id}/quotations/{id}/send/` | Send `DRAFT` estimate to Customer (`-> AWAITING_CUSTOMER_APPROVAL`) | Support / Admin | ✅ Implemented |
| POST | `/bookings/{booking_id}/quotations/{id}/approve/` | Approve estimate (Customer in App, or Support recording `WHATSAPP`/`PHONE` approval) | Customer / Support / Admin | ✅ Implemented |
| POST | `/bookings/{booking_id}/quotations/{id}/reject/` | Decline estimate with reason (App or Support offline record) | Customer / Support / Admin | ✅ Implemented |

### Payments, Commission & Weekly Payouts (`/api/v1/payments/` & Booking Payment Routes)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| GET | `/payments/config/` | Check `demo_mode_enabled` & selectable methods (`DEMO`, `ESEWA`, `KHALTI`, `BANK_TRANSFER` in dev) | Authenticated | ✅ Implemented |
| POST | `/bookings/{booking_id}/payment/initiate/` | Initiate server payment session (returns HMAC demo reference in dev) | Customer | 🧪 Dev Demo Mode |
| POST | `/bookings/{booking_id}/payment/verify/` | Verify payment server-side (`PAID`/`FAILED`/`CANCELLED`), complete booking & record 95% tech earning | Customer | 🧪 Dev Demo Mode |
| POST | `/bookings/{booking_id}/payment/confirm-manual/` | Support/Admin confirms received offline/QR payment (`ESEWA`/`KHALTI`/`BANK_TRANSFER`/`CASH`, `is_demo=False`, optional `receipt_image` max 5 MB & `transaction_reference`) -> `COMPLETED` + 5% earning + notifications to Customer & Technician | Support / Admin | ✅ Implemented |
| POST | `/bookings/{booking_id}/payment/record-demo/` | Legacy backend dev-only simulated Demo payment (`is_demo=True`, 503 if `ENABLE_DEMO_PAYMENTS=False`); Support Portal UI uses `confirm-manual/` only | Support / Admin | 🧪 Dev Demo Mode |
| GET | `/bookings/{booking_id}/payment/` | View booking payment receipt/status | Participant / Support / Admin | ✅ Implemented |
| POST | `/bookings/{booking_id}/payment/confirm-cash/` | Idempotent cash confirmation (Support/Admin) | Support / Admin | ✅ Implemented |
| POST | `/bookings/{booking_id}/payment/refund/` | Record full or partial payment refund with Admin audit log | Admin | ✅ Implemented |
| GET | `/payments/` | List payment ledger | Authenticated (role-scoped) | ✅ Implemented |
| GET | `/payments/technician/earnings/` | View net earnings, 5% commission deductions & pending/paid breakdown | Technician | ✅ Implemented |
| GET | `/payments/technician/payouts/` | View weekly Monday payout batch history | Technician | ✅ Implemented |
| GET / POST | `/payments/technician/payout-methods/` | View or set default Bank / eSewa / Khalti payout method | Technician | ✅ Implemented |
| GET | `/payments/admin/financial-summary/` | Total payments, refunds, 5% commission earned, technician net payable, batch stats | Admin | ✅ Implemented |
| GET / POST | `/payments/admin/payouts/` | List payout batches or generate weekly Mon–Sun Monday payout batches | Admin | ✅ Implemented |
| POST | `/payments/admin/payouts/{id}/process/` | Move batch `PENDING -> PROCESSING` | Admin | ✅ Implemented |
| POST | `/payments/admin/payouts/{id}/mark-paid/` | Mark batch `PAID` (requires `transaction_reference`) | Admin | ✅ Implemented |
| POST | `/payments/admin/payouts/{id}/mark-failed/` | Mark batch `FAILED` (`failure_reason`) | Admin | ✅ Implemented |

### Reviews, Complaints & Notifications

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| POST | `/bookings/{booking_id}/review/` | Submit 1–5 star customer review after completion | Customer | ✅ Implemented |
| POST | `/bookings/{booking_id}/complaint/` | Submit booking complaint | Customer / Support | ✅ Implemented |
| GET | `/complaints/` | List complaints | Authenticated (role-scoped) | ✅ Implemented |
| GET | `/complaints/{id}/` | View complaint details | Owner / Support / Admin | ✅ Implemented |
| POST | `/complaints/{id}/resolve/` | Transition/resolve complaint (`IN_REVIEW`/`RESOLVED`/`CLOSED`) | Admin | ✅ Implemented |
| GET | `/notifications/` | List notifications (filterable by `is_read`) | Authenticated | ✅ Implemented |
| POST | `/notifications/{id}/read/` | Mark notification read | Authenticated | ✅ Implemented |
| POST | `/notifications/read-all/` | Mark all unread notifications read | Authenticated | ✅ Implemented |

### Admin Operations Portal (`/api/v1/admin/`)

| Method | Endpoint | Description | Auth Required | Status |
|---|---|---|---|---|
| GET | `/admin/stats/` | Operational KPIs including `business_model`, commission rules, support count & status counts | Admin | ✅ Implemented |
| GET / PATCH | `/admin/config/` | View or update `PlatformConfiguration` (`MANAGED`/`DIRECT`/`HYBRID`, commission %, basis, Support phones, `payment_instructions` & multipart `payment_qr_image`) | Admin | ✅ Implemented |
| POST | `/admin/support-users/` | Create a `CUSTOMER_SUPPORT` officer account | Admin | ✅ Implemented |
| GET | `/admin/users/` | List/filter users (`role`, `is_active`, `search`) | Support (read) / Admin | ✅ Implemented |
| POST | `/admin/users/{id}/toggle-active/` | Suspend or reactivate user account with mandatory audit reason | Admin | ✅ Implemented |
| GET | `/admin/technicians/` | List all technicians across verification states | Support (read) / Admin | ✅ Implemented |
| GET / POST / PATCH | `/admin/categories/` & `/admin/categories/{id}/` | Create, edit, reorder & toggle service categories | Admin | ✅ Implemented |
| GET / POST / PATCH | `/admin/services/` & `/admin/services/{id}/` | Create, edit & toggle specific services | Admin | ✅ Implemented |
| GET | `/admin/quotations/` | Monitor Price Estimate versions across all bookings | Admin | ✅ Implemented |
| GET | `/admin/reviews/` & `.../toggle-visibility/` | Moderate customer reviews and recalculate ratings | Admin | ✅ Implemented |
| GET | `/admin/audit-logs/` | Inspect immutable `AdminAuditLog` records | Admin | ✅ Implemented |
| GET | `/admin/verification-logs/` | Inspect `TechnicianVerificationLog` records | Admin | ✅ Implemented |
