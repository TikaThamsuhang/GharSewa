# GHARSEWA — API Documentation
*Document version: 1.0 | 2026-11-27 | Phase 1*

> [!NOTE]
> This document is a living reference. Endpoints will be added as they are implemented.

---

## Base URL

```
http://localhost:8000/api/v1/        # Development
https://api.gharsewa.com.np/api/v1/  # Production (future)
```

---

## Authentication

All protected endpoints require a Bearer JWT access token:

```
Authorization: Bearer <access_token>
```

---

## Standard Response Envelopes

### Success

```json
{
  "success": true,
  "data": { ... },
  "meta": {
    "count": 10,
    "next": "...",
    "previous": null
  }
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

---

## Endpoints

### Authentication

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| POST | `/auth/register/` | Register new user (`CUSTOMER` or `TECHNICIAN`) and send phone OTP | No | ✅ Implemented |
| POST | `/auth/verify-phone/` | Verify 6-digit phone OTP and return JWT tokens | No | ✅ Implemented |
| POST | `/auth/resend-otp/` | Resend phone verification OTP (60s cooldown) | No | ✅ Implemented |
| POST | `/auth/login/` | Log in with phone number + password (requires `phone_verified`) | No | ✅ Implemented |
| POST | `/auth/token/refresh/` | Exchange refresh token for new access/refresh tokens | No | ✅ Implemented |
| POST | `/auth/logout/` | Blacklist refresh token | Yes | ✅ Implemented |
| GET / PATCH | `/auth/me/` | View or update own basic profile details | Yes | ✅ Implemented |
| POST | `/auth/password/change/` | Change current password | Yes | ✅ Implemented |
| POST | `/auth/device-token/` | Register or update FCM device token | Yes | ✅ Implemented |

### Customers

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET / PATCH | `/customers/profile/` | Get or update own customer profile | Yes (Customer) | ✅ Implemented |
| GET / POST | `/customers/addresses/` | List or add own service addresses | Yes (Customer) | ✅ Implemented |
| GET / PATCH / DELETE | `/customers/addresses/{id}/` | Retrieve, update, or soft-delete address | Yes (Customer) | ✅ Implemented |

### Technicians

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET / PATCH | `/technicians/profile/` | Get or update own technician profile & availability | Yes (Technician) | ✅ Implemented |
| POST | `/technicians/verification/` | Submit or resubmit citizenship/NID document | Yes (Technician) | ✅ Implemented |
| GET | `/technicians/verification/logs/` | View own verification audit history | Yes (Technician) | ✅ Implemented |
| GET / POST | `/technicians/services/` | List or add own service offerings | Yes (Technician) | ✅ Implemented |
| PATCH / DELETE | `/technicians/services/{id}/` | Update or remove own service offering | Yes (Technician) | ✅ Implemented |
| GET / POST | `/technicians/areas/` | List or add own service areas | Yes (Technician) | ✅ Implemented |
| DELETE | `/technicians/areas/{id}/` | Remove own service area | Yes (Technician) | ✅ Implemented |
| GET | `/technicians/` | List/search **VERIFIED** technicians only | No | ✅ Implemented |
| GET | `/technicians/{id}/public/` | View verified technician public profile | No | ✅ Implemented |
| POST | `/technicians/{id}/verification-decision/` | Approve, reject, or suspend technician | Yes (Admin) | ✅ Implemented |
| GET | `/technicians/{id}/id-document/` | Download private technician ID document | Yes (Admin) | ✅ Implemented |

### Services & Categories

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET | `/services/categories/` | List active categories | No | ✅ Implemented |
| GET | `/services/categories/{slug}/` | Get active category detail + services | No | ✅ Implemented |
| GET | `/services/` | List/search active services | No | ✅ Implemented |
| GET | `/services/{id}/` | Get active service detail | No | ✅ Implemented |

### Bookings

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| POST | `/bookings/` | Create booking (`QUOTE_REQUIRED` or `INSPECTION_FIRST`) | Yes (Customer) | ✅ Implemented |
| GET | `/bookings/` | List own bookings (filterable by `status`, `booking_type`) | Yes | ✅ Implemented |
| GET | `/bookings/{id}/` | Get booking detail | Yes (Participant/Admin) | ✅ Implemented |
| GET | `/bookings/{id}/history/` | Get booking activity & status audit log | Yes (Participant/Admin) | ✅ Implemented |
| POST | `/bookings/{id}/accept/` | Accept booking request | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/reject/` | Reject booking request | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/schedule-inspection/` | Schedule inspection (`INSPECTION_FIRST`) | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/complete-inspection/` | Mark inspection completed (`INSPECTION_FIRST`) | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/direct-agreement/propose/` | Propose direct price after inspection | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/direct-agreement/approve/` | Approve proposed direct price (`→ CONFIRMED`) | Yes (Customer) | ✅ Implemented |
| POST | `/bookings/{id}/start/` | Start work (`CONFIRMED → IN_PROGRESS`) | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/complete/` | Mark work completed (`IN_PROGRESS → COMPLETED`) | Yes (Technician) | ✅ Implemented |
| POST | `/bookings/{id}/confirm-completion/` | Customer confirms completion | Yes (Customer) | ✅ Implemented |
| POST | `/bookings/{id}/cancel/` | Cancel booking with reason | Yes (Participant) | ✅ Implemented |
| POST | `/bookings/{id}/dispute/` | Raise a dispute with reason | Yes (Participant) | ✅ Implemented |
| POST | `/bookings/{id}/resolve-dispute/` | Resolve dispute (`COMPLETED` or `CANCELLED`) | Yes (Admin) | ✅ Implemented |
| POST | `/bookings/{id}/attachments/` | Upload problem or before/after photos | Yes (Participant) | ✅ Implemented |

### Quotations

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| POST | `/bookings/{booking_id}/quotations/` | Submit new/revised itemized quotation version | Yes (Technician) | ✅ Implemented |
| GET | `/bookings/{booking_id}/quotations/` | List all immutable quotation versions | Yes (Participant/Admin) | ✅ Implemented |
| GET | `/bookings/{booking_id}/quotations/{id}/` | View specific quotation version | Yes (Participant/Admin) | ✅ Implemented |
| POST | `/bookings/{booking_id}/quotations/{id}/approve/` | Approve valid quotation (`→ CONFIRMED`) | Yes (Customer) | ✅ Implemented |
| POST | `/bookings/{booking_id}/quotations/{id}/reject/` | Reject quotation (`→ QUOTATION_REJECTED`) | Yes (Customer) | ✅ Implemented |

### Reviews

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| POST | `/bookings/{booking_id}/review/` | Submit review on confirmed completed booking | Yes (Customer) | ✅ Implemented |
| GET | `/technicians/{id}/reviews/` | List visible reviews for verified technician | No | ✅ Implemented |

### Complaints

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| POST | `/bookings/{booking_id}/complaint/` | Submit complaint about a booking | Yes (Customer) | ✅ Implemented |
| GET | `/complaints/` | List own complaints (or all for admin) | Yes | ✅ Implemented |
| GET | `/complaints/{id}/` | View complaint detail | Yes (Owner/Admin) | ✅ Implemented |
| POST | `/complaints/{id}/resolve/` | Update status / resolve complaint | Yes (Admin) | ✅ Implemented |

### Payments

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET | `/payments/` | List payment/earnings records | Yes | ✅ Implemented |
| GET | `/bookings/{booking_id}/payment/` | View payment record for a booking | Yes (Participant/Admin) | ✅ Implemented |
| POST | `/bookings/{booking_id}/payment/confirm-cash/` | Confirm manual cash payment (idempotent) | Yes (Admin) | ✅ Implemented |

### Notifications

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET | `/notifications/` | List own notifications (filterable by `is_read`) | Yes | ✅ Implemented |
| POST | `/notifications/{id}/read/` | Mark notification as read | Yes | ✅ Implemented |
| POST | `/notifications/read-all/` | Mark all unread notifications as read | Yes | ✅ Implemented |

### Admin Portal Operations (`/api/v1/admin/`)

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET | `/admin/stats/` | Operational dashboard KPIs (users, technicians, bookings, complaints, NPR revenue) | Yes (Admin) | ✅ Implemented |
| GET | `/admin/users/` | List/search all accounts (`role`, `is_active`) | Yes (Admin) | ✅ Implemented |
| POST | `/admin/users/{id}/toggle-active/` | Suspend or reactivate an account with reason + audit log | Yes (Admin) | ✅ Implemented |
| GET | `/admin/technicians/` | List all technicians across all verification statuses | Yes (Admin) | ✅ Implemented |
| GET / POST | `/admin/categories/` | List all categories or create a new category | Yes (Admin) | ✅ Implemented |
| PATCH | `/admin/categories/{id}/` | Edit, reorder, or toggle category active state | Yes (Admin) | ✅ Implemented |
| GET / POST | `/admin/services/` | List all services or create a new service | Yes (Admin) | ✅ Implemented |
| PATCH | `/admin/services/{id}/` | Edit or toggle service active state | Yes (Admin) | ✅ Implemented |
| GET | `/admin/quotations/` | Monitor quotation activity across bookings | Yes (Admin) | ✅ Implemented |
| GET | `/admin/reviews/` | List all reviews for moderation | Yes (Admin) | ✅ Implemented |
| POST | `/admin/reviews/{id}/toggle-visibility/` | Hide/restore review and recalculate technician rating | Yes (Admin) | ✅ Implemented |
| GET | `/admin/audit-logs/` | List administrative audit logs | Yes (Admin) | ✅ Implemented |
| GET | `/admin/verification-logs/` | List technician verification audit logs | Yes (Admin) | ✅ Implemented |

### Health Check

| Method | Endpoint | Description | Auth Required | Status |
|--------|----------|-------------|---------------|--------|
| GET | `/health/` | Server health check | No | ✅ Implemented |

---

*Endpoints will be expanded with request/response schemas as they are implemented.*
