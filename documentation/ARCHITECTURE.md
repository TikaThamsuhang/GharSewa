# GHARSEWA — System Architecture
*Document version: 1.0 | 2026-11-27 | Phase 1*

---

## Overview

GHARSEWA is a **modular monolithic backend** serving a **Flutter mobile application** via a versioned REST API.

```mermaid
flowchart TD
    subgraph Client["Mobile Clients"]
        A["Flutter App (Android)"]
        B["Flutter App (iOS)"]
    end

    subgraph API["Backend — Django REST Framework"]
        C["REST API v1\n/api/v1/"]
        D["Django Admin\n/admin/"]
    end

    subgraph Services["Supporting Services"]
        E["PostgreSQL 17\nPrimary Database"]
        F["Cloudflare R2 / S3\nFile & Image Storage"]
        G["Firebase FCM\nPush Notifications"]
        H["Celery + Redis\nBackground Tasks (Phase 2)"]
    end

    A -- HTTPS + JWT --> C
    B -- HTTPS + JWT --> C
    C --> E
    C --> F
    C --> G
    C -.-> H
    D --> E
```

---

## Backend Architecture

### Design Pattern: Modular Monolith

A single Django project with clearly separated Django applications. Each application owns its models, serializers, views, permissions, and service functions.

**Why not microservices?**  
This is a solo-developer MVP. Microservices add significant operational overhead (service discovery, inter-service communication, distributed tracing, multiple deployments). We achieve the same code separation benefits through Django's application structure without the complexity.

**Why modular?**  
Each Django app has a single responsibility. If Phase 3 requires splitting some concerns into separate services, each app boundary maps cleanly to a potential service.

---

## Django Application Responsibilities

```mermaid
flowchart LR
    accounts["accounts\nUser model, JWT auth,\nregistration, roles"]
    customers["customers\nCustomer profile,\naddresses"]
    technicians["technicians\nTechnician profile,\nverification, skills,\nservice areas"]
    services["services\nService categories,\nservice listings,\ntechnician_services"]
    bookings["bookings\nBooking requests,\nstatus machine,\nstatus history,\nattachments"]
    quotations["quotations\nQuotation submission,\nrevisions, approval"]
    reviews["reviews\nRatings and reviews\nfor technicians"]
    complaints["complaints\nCustomer complaints,\nresolution workflow"]
    payments["payments\nPayment records,\nmanual confirmation"]
    notifications["notifications\nFCM push, in-app\nnotification centre"]
    common["common\nBase models, permissions,\nutils, validators,\npagination"]
```

---

## Authentication & Authorisation Flow

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant API as Django API
    participant DB as PostgreSQL

    App->>API: POST /api/v1/auth/register/
    API->>DB: Create User + Profile
    API-->>App: 201 Created

    App->>API: POST /api/v1/auth/login/
    API->>DB: Verify credentials
    API-->>App: {access_token, refresh_token}

    App->>API: GET /api/v1/bookings/ (Bearer access_token)
    API->>API: Validate JWT, extract user_id + role
    API->>API: Check object-level permissions
    API->>DB: Filtered query (own records only)
    API-->>App: 200 {data}

    App->>API: POST /api/v1/auth/token/refresh/
    API-->>App: {new access_token}
```

**Token strategy:**
- Access token: short-lived (15–60 minutes)
- Refresh token: longer-lived (7–30 days), stored in Flutter Secure Storage
- On 401, Flutter automatically requests a new access token using the refresh token

---

## Role-Based Access Control

Roles are stored on the `User` model and enforced by **custom DRF permission classes** in the backend.

Flutter only *shows* role-appropriate screens for usability. It never *enforces* security.

| Role | Identifier | Description |
|------|-----------|-------------|
| Customer | `CUSTOMER` | Registered customer |
| Technician | `TECHNICIAN` | Registered service provider |
| Administrator | `ADMIN` | Django staff / superuser |

---

## API Design

- Base URL: `/api/v1/`
- Format: JSON
- Authentication: Bearer JWT token
- Versioning: URL-based (`/api/v1/`, `/api/v2/`)
- Pagination: Cursor or page-based, configurable per endpoint
- Error format: Consistent structured error responses

```json
{
  "success": false,
  "error": {
    "code": "BOOKING_INVALID_TRANSITION",
    "message": "Cannot mark a pending booking as completed.",
    "field": null
  }
}
```

---

## Booking State Machine

Supports `QUOTE_REQUIRED` and `INSPECTION_FIRST` booking types:

```mermaid
stateDiagram-v2
    [*] --> REQUESTED : Customer submits request
    REQUESTED --> ACCEPTED : Technician accepts
    REQUESTED --> REJECTED : Technician rejects
    REQUESTED --> CANCELLED : Customer cancels

    ACCEPTED --> INSPECTION_SCHEDULED : Technician schedules inspection (INSPECTION_FIRST)
    ACCEPTED --> QUOTATION_SENT : Technician sends quote
    ACCEPTED --> CANCELLED : Either party cancels

    INSPECTION_SCHEDULED --> INSPECTION_COMPLETED : Technician finishes inspection
    INSPECTION_SCHEDULED --> CANCELLED : Either party cancels

    INSPECTION_COMPLETED --> QUOTATION_SENT : Technician sends formal quote
    INSPECTION_COMPLETED --> CONFIRMED : Customer approves direct price agreement
    INSPECTION_COMPLETED --> CANCELLED : Either party cancels

    QUOTATION_SENT --> CONFIRMED : Customer approves quote
    QUOTATION_SENT --> QUOTATION_REJECTED : Customer rejects quote
    QUOTATION_SENT --> CANCELLED : Either party cancels
    QUOTATION_REJECTED --> QUOTATION_SENT : Technician revises quote
    QUOTATION_REJECTED --> CANCELLED : Either party cancels

    CONFIRMED --> IN_PROGRESS : Technician starts work
    CONFIRMED --> CANCELLED : Either party cancels

    IN_PROGRESS --> COMPLETED : Technician marks done
    IN_PROGRESS --> DISPUTED : Either party raises dispute

    DISPUTED --> COMPLETED : Admin resolves
    DISPUTED --> CANCELLED : Admin cancels

    COMPLETED --> [*]
    REJECTED --> [*]
    CANCELLED --> [*]
```

---

## Image & File Storage

- **Technician verification documents:** Stored in **private storage** (`PRIVATE_STORAGE_ROOT` outside `/media/` in local dev; private Cloudflare R2 / S3 bucket in production). Never publicly served — accessible **only** via admin-authenticated endpoint (`IsAdminRole`).
- **Profile photos:** Stored in public media/bucket.
- **Job photos (before/after):** Stored in public media/bucket. Accessible to both parties of that booking.

Phase 1: Local file storage (`MEDIA_ROOT`) is acceptable for development and early staging.  
Production: Cloudflare R2 (or Amazon S3) using `django-storages`.

---

## Push Notification Architecture

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant FCM as Firebase FCM
    participant API as Django API

    App->>API: POST /api/v1/notifications/device-token/
    Note over App,API: Register FCM token on login

    API->>FCM: Send push notification
    FCM->>App: Deliver notification
```

- Device tokens stored in `device_tokens` table (one per user per device)
- Celery (Phase 2) handles async notification sending; for Phase 1, synchronous sending is acceptable

---

## Flutter Application Architecture

```mermaid
flowchart TD
    subgraph Features
        auth["authentication/"]
        cust["customer/\n(home, search, bookings, reviews)"]
        tech["technician/\n(dashboard, profile, requests, earnings)"]
    end

    subgraph Core
        network["networking/\n(Dio + interceptors)"]
        routing["routing/\n(GoRouter)"]
        theme["theme/\n(colours, typography)"]
        storage["storage/\n(Flutter Secure Storage)"]
        constants["constants/"]
    end

    subgraph Shared
        widgets["widgets/\n(common UI components)"]
        models["models/\n(shared data models)"]
        services["services/\n(shared business logic)"]
    end

    Features --> Core
    Features --> Shared
    Core --> network
    Core --> routing
    Core --> theme
    Core --> storage
```

**State management:** Riverpod providers own API state. UI reads from providers.  
**Navigation:** GoRouter with redirect guards for auth and role.

---

## Deployment (Production Target)

| Component | Recommended |
|-----------|-------------|
| Server | Ubuntu VPS (DigitalOcean / Hetzner) |
| Web server | Nginx |
| App server | Gunicorn |
| Database | PostgreSQL 17 |
| File storage | Cloudflare R2 |
| SSL | Let's Encrypt |
| Process manager | systemd or Supervisor |
| Background tasks | Celery + Redis (Phase 2) |

> [!NOTE]
> Production deployment configuration is not in scope for Phase 1 development. All setup instructions in `SETUP_GUIDE.md` cover the local development environment.

---

## Security Architecture

| Concern | Implementation |
|---------|---------------|
| Authentication | JWT (SimpleJWT) |
| Password hashing | Django's PBKDF2 (default) |
| Input validation | DRF serializer validation |
| Role enforcement | Custom DRF permission classes (backend) |
| Object ownership | Custom queryset filtering per user |
| Secret management | python-environ + `.env` file |
| File upload safety | Extension whitelist + size limits |
| CORS | django-cors-headers (mobile-only origins) |
| Rate limiting | django-ratelimit (Phase 2) |
| HTTPS | Required in production (Nginx + Let's Encrypt) |
| Sensitive file access | Private bucket, pre-signed URLs |
