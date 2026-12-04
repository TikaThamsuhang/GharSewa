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
| POST | `/auth/device-token/` | Register FCM device token | Yes | Planned (Stage E) |

### Customers

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| GET | `/customers/profile/` | Get own customer profile | Yes (Customer) |
| PATCH | `/customers/profile/` | Update customer profile | Yes (Customer) |
| GET | `/customers/addresses/` | List own addresses | Yes (Customer) |
| POST | `/customers/addresses/` | Add an address | Yes (Customer) |
| PATCH | `/customers/addresses/{id}/` | Update an address | Yes (Customer) |
| DELETE | `/customers/addresses/{id}/` | Delete an address | Yes (Customer) |

### Technicians

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| GET | `/technicians/profile/` | Get own technician profile | Yes (Technician) |
| PATCH | `/technicians/profile/` | Update technician profile | Yes (Technician) |
| POST | `/technicians/verification/` | Submit verification document | Yes (Technician) |
| GET | `/technicians/{id}/public/` | View technician public profile | No |
| GET | `/technicians/` | List/search technicians | No |
| GET | `/technicians/services/` | List own services | Yes (Technician) |
| POST | `/technicians/services/` | Add a service offering | Yes (Technician) |
| PATCH | `/technicians/services/{id}/` | Update service offering | Yes (Technician) |

### Services & Categories

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| GET | `/services/categories/` | List active categories | No |
| GET | `/services/categories/{slug}/` | Get category detail | No |
| GET | `/services/` | List active services | No |
| GET | `/services/{id}/` | Get service detail | No |

### Bookings

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| POST | `/bookings/` | Create booking request | Yes (Customer) |
| GET | `/bookings/` | List own bookings | Yes |
| GET | `/bookings/{id}/` | Get booking detail | Yes (Owner) |
| GET | `/bookings/{id}/history/` | Get booking status history | Yes (Owner) |
| POST | `/bookings/{id}/cancel/` | Cancel a booking | Yes (Owner) |
| POST | `/bookings/{id}/accept/` | Accept booking request | Yes (Technician) |
| POST | `/bookings/{id}/reject/` | Reject booking request | Yes (Technician) |
| POST | `/bookings/{id}/start/` | Mark booking In Progress | Yes (Technician) |
| POST | `/bookings/{id}/complete/` | Mark booking Completed | Yes (Technician) |
| POST | `/bookings/{id}/confirm-completion/` | Customer confirms completion | Yes (Customer) |

### Quotations

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| POST | `/bookings/{booking_id}/quotations/` | Submit quotation | Yes (Technician) |
| GET | `/bookings/{booking_id}/quotations/` | List quotations for booking | Yes (Owner) |
| POST | `/bookings/{booking_id}/quotations/{id}/approve/` | Approve quotation | Yes (Customer) |
| POST | `/bookings/{booking_id}/quotations/{id}/reject/` | Reject quotation | Yes (Customer) |

### Reviews

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| POST | `/bookings/{booking_id}/review/` | Submit review | Yes (Customer) |
| GET | `/technicians/{id}/reviews/` | List technician reviews | No |

### Complaints

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| POST | `/bookings/{booking_id}/complaint/` | Submit complaint | Yes (Customer) |
| GET | `/complaints/` | List own complaints | Yes (Customer) |

### Notifications

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| GET | `/notifications/` | List notifications | Yes |
| POST | `/notifications/{id}/read/` | Mark as read | Yes |
| POST | `/notifications/read-all/` | Mark all as read | Yes |

### Health Check

| Method | Endpoint | Description | Auth Required |
|--------|----------|-------------|---------------|
| GET | `/health/` | Server health check | No |

---

*Endpoints will be expanded with request/response schemas as they are implemented.*
