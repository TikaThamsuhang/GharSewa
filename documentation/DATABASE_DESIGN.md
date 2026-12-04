# GHARSEWA — Database Design
*Document version: 1.0 | 2026-11-27 | Phase 1*

---

## Design Principles

1. Single central `users` table — no separate auth tables per role.
2. Customer and technician profile data separated into dedicated profile tables.
3. Booking status is tracked in a `booking_status_history` table — full audit trail.
4. Quotations are separate from bookings — supports revision history.
5. Financial values stored as `DECIMAL(12,2)` — never float.
6. All important tables carry `created_at` and `updated_at` timestamps.
7. Soft deletion preferred (`is_active`, `deleted_at`) over hard deletes.
8. Customer addresses stored separately and never unnecessarily exposed.

---

## Entity-Relationship Diagram

```mermaid
erDiagram
    users {
        uuid id PK
        string phone_number UK
        string email UK
        string password_hash
        string first_name
        string last_name
        string role
        bool is_active
        bool phone_verified
        string profile_photo_url
        datetime created_at
        datetime updated_at
    }

    customer_profiles {
        uuid id PK
        uuid user_id FK
        string preferred_language
        datetime created_at
        datetime updated_at
    }

    technician_profiles {
        uuid id PK
        uuid user_id FK
        string bio
        int years_experience
        string verification_status
        string id_document_url
        bool is_available
        decimal average_rating
        int total_reviews
        datetime verified_at
        datetime created_at
        datetime updated_at
    }

    addresses {
        uuid id PK
        uuid user_id FK
        string label
        string street_address
        string city
        string district
        string province
        decimal latitude
        decimal longitude
        bool is_default
        bool is_active
        datetime created_at
    }

    service_categories {
        uuid id PK
        string name
        string slug UK
        string description
        string icon_url
        int display_order
        bool is_active
        datetime created_at
        datetime updated_at
    }

    services {
        uuid id PK
        uuid category_id FK
        string name
        string description
        bool is_active
        datetime created_at
        datetime updated_at
    }

    technician_services {
        uuid id PK
        uuid technician_id FK
        uuid service_id FK
        string description
        decimal min_price
        decimal max_price
        bool is_active
        datetime created_at
    }

    technician_service_areas {
        uuid id PK
        uuid technician_id FK
        string city
        string district
        decimal latitude
        decimal longitude
        int radius_km
        bool is_active
    }

    bookings {
        uuid id PK
        uuid customer_id FK
        uuid technician_id FK
        uuid service_id FK
        uuid address_id FK
        string booking_type
        string fulfillment_mode
        string status
        string description
        datetime preferred_datetime
        datetime confirmed_datetime
        datetime expires_at
        decimal direct_agreed_price
        string direct_agreement_description
        uuid direct_agreement_proposed_by FK
        uuid direct_agreement_approved_by FK
        datetime direct_agreement_approved_at
        datetime technician_completed_at
        datetime customer_confirmed_at
        decimal final_price
        string cancellation_reason
        string cancelled_by
        datetime created_at
        datetime updated_at
    }

    booking_activity_logs {
        uuid id PK
        uuid booking_id FK
        uuid actor_id FK
        string action
        string from_status
        string to_status
        string note
        datetime created_at
    }

    technician_verification_logs {
        uuid id PK
        uuid technician_id FK
        uuid actor_id FK
        string action
        string from_status
        string to_status
        string reason
        datetime created_at
    }

    booking_attachments {
        uuid id PK
        uuid booking_id FK
        uuid uploaded_by FK
        string file_url
        string attachment_type
        string description
        datetime created_at
    }

    quotations {
        uuid id PK
        uuid booking_id FK
        uuid technician_id FK
        int version
        decimal labour_cost
        decimal material_cost
        decimal additional_cost
        decimal total_amount
        string description
        datetime valid_until
        string status
        string rejection_reason
        datetime customer_response_at
        datetime created_at
        datetime updated_at
    }

    reviews {
        uuid id PK
        uuid booking_id FK UK
        uuid customer_id FK
        uuid technician_id FK
        int rating
        string comment
        bool is_visible
        datetime created_at
    }

    complaints {
        uuid id PK
        uuid booking_id FK
        uuid submitted_by FK
        string subject
        string description
        string status
        string resolution_note
        uuid resolved_by FK
        datetime created_at
        datetime updated_at
    }

    payments {
        uuid id PK
        uuid booking_id FK UK
        decimal amount
        string currency
        string payment_method
        string status
        string transaction_reference
        string notes
        uuid confirmed_by FK
        datetime paid_at
        datetime created_at
        datetime updated_at
    }

    notifications {
        uuid id PK
        uuid user_id FK
        string title
        string body
        string notification_type
        uuid reference_id
        string reference_type
        bool is_read
        datetime read_at
        datetime created_at
    }

    device_tokens {
        uuid id PK
        uuid user_id FK
        string fcm_token
        string platform
        datetime created_at
        datetime updated_at
    }

    users ||--o| customer_profiles : "has"
    users ||--o| technician_profiles : "has"
    users ||--o{ addresses : "owns"
    users ||--o{ device_tokens : "registers"
    users ||--o{ notifications : "receives"
    technician_profiles ||--o{ technician_services : "offers"
    technician_profiles ||--o{ technician_service_areas : "covers"
    technician_profiles ||--o{ technician_verification_logs : "audited by"
    service_categories ||--o{ services : "contains"
    services ||--o{ technician_services : "offered via"
    bookings }o--|| users : "customer"
    bookings }o--|| technician_profiles : "technician"
    bookings }o--|| services : "for service"
    bookings }o--|| addresses : "at address"
    bookings ||--o{ booking_activity_logs : "tracked by"
    bookings ||--o{ booking_attachments : "has"
    bookings ||--o{ quotations : "quoted via"
    bookings ||--o| reviews : "results in"
    bookings ||--o| complaints : "escalated via"
    bookings ||--o| payments : "paid via"
```

---

## Table Descriptions

### `users`
Central account table. All roles use the same User record.  
`phone_number`: Required Nepalese phone number (normalized to E.164 `+97798XXXXXXXX`).  
`email`: Optional, nullable, unique when provided.  
`role` field: `CUSTOMER`, `TECHNICIAN` (initially; `ADMIN` = Django staff flag).  
`phone_verified`: Required for account activation (`is_active` / login gate). Separate from technician verification.

### `customer_profiles`
One-to-one with users (CUSTOMER role only). Stores customer-specific preferences.  
Thin for Phase 1; will grow to store loyalty points, preferences in future.

### `technician_profiles`
One-to-one with users (TECHNICIAN role only).  
`verification_status`: `PENDING_VERIFICATION`, `VERIFIED`, `REJECTED`, `SUSPENDED`.  
**Business rule:** Only `VERIFIED` technicians are visible in public search and eligible to receive bookings.  
`id_document_url`: private storage URL for NID/citizenship scan.  
`average_rating` and `total_reviews` are denormalised for fast profile reads (recalculated when reviews are submitted).

### `addresses`
Belongs to a user. Used for booking delivery location.  
Customers typically add home/work addresses. Lat/lng used for distance calculations.  
`label`: "Home", "Office", "Rental", etc.

### `service_categories`
Admin-managed. `is_active` controls visibility. No code change needed to add new categories.  
`slug` for URL-friendly identifiers. `display_order` for sorted browsing.

### `services`
Specific services within a category (e.g. "Pipe Repair" under "Plumbing").  
`is_active` controls visibility independently of category.

### `technician_services`
Junction table between `technician_profiles` and `services`.  
Technician sets price range and description per service.

### `technician_service_areas`
Which areas a technician serves. Phase 1: city/district level.  
Phase 2: PostGIS polygon or radius-based.

### `bookings`
Core transactional entity.  
`booking_type`: `QUOTE_REQUIRED` or `INSPECTION_FIRST`.  
`fulfillment_mode`: `MARKETPLACE` (Phase 1; extensible to `MANAGED` in Phase 3).  
`status` enforces the state machine (backend-validated transitions only).  
`direct_agreed_price`, `direct_agreement_description`, `direct_agreement_proposed_by`, `direct_agreement_approved_by`, `direct_agreement_approved_at`: record customer-approved direct agreements after `INSPECTION_COMPLETED`.  
`expires_at`: optional expiry timestamp preparing for future automatic booking expiry.  
`technician_completed_at` & `customer_confirmed_at`: track two-step completion sign-off.  
`final_price` is set after quotation approval or direct agreement approval.  
Soft reference to address (stored at booking creation time to avoid address change issues).

### `booking_activity_logs`
Records every status transition, quotation submission/approval/rejection, direct price agreement, and dispute resolution — actor, action, previous status, new status, timestamp, and reason/note.

### `technician_verification_logs`
Records every verification submission, resubmission, admin approval, rejection, and suspension — actor, action, previous status, new status, timestamp, and reason.

### `booking_attachments`
Photos uploaded by customer (problem photos) or technician (before/after job photos).  
`attachment_type`: `CUSTOMER_PHOTO`, `BEFORE_PHOTO`, `AFTER_PHOTO`.

### `quotations`
Separate from bookings. Supports immutable version history.  
`version` increments on each resubmission (`(booking_id, version)` unique).  
`labour_cost`, `material_cost`, `additional_cost`, `total_amount`: transparent cost breakdown.  
`valid_until`: quotation expiry timestamp.  
`status`: `PENDING`, `APPROVED`, `REJECTED`, `EXPIRED`.  
`customer_response_at`: timestamp when customer approved or rejected.

### `reviews`
One review per booking (unique constraint on `booking_id`).  
`is_visible` allows admin to hide inappropriate reviews without deleting.

### `complaints`
Linked to a booking. `status`: `OPEN`, `IN_REVIEW`, `RESOLVED`, `CLOSED`.

### `payments`
One payment record per booking.  
`payment_method`: `CASH`, `ESEWA`, `KHALTI`.  
`status`: `PENDING`, `PAID`, `FAILED`, `REFUNDED`.  
Phase 1: manual cash confirmation by admin.

### `notifications`
In-app notification store. `reference_id` + `reference_type` allow linking to any entity (booking, quotation, etc.).

### `device_tokens`
FCM tokens per device. One user may have multiple devices.  
Tokens updated on each app login.

---

## Booking Status Transitions (Allowed)

| From | To | Who / Condition |
|------|----|-----------------|
| REQUESTED | ACCEPTED | Technician |
| REQUESTED | REJECTED | Technician |
| REQUESTED | CANCELLED | Customer |
| ACCEPTED | INSPECTION_SCHEDULED | Technician (`INSPECTION_FIRST` only) |
| ACCEPTED | QUOTATION_SENT | Technician |
| ACCEPTED | CANCELLED | Customer or Technician |
| INSPECTION_SCHEDULED | INSPECTION_COMPLETED | Technician (`INSPECTION_FIRST` only) |
| INSPECTION_SCHEDULED | CANCELLED | Customer or Technician |
| INSPECTION_COMPLETED | QUOTATION_SENT | Technician (`INSPECTION_FIRST` formal quote) |
| INSPECTION_COMPLETED | CONFIRMED | Customer (approves direct price agreement) |
| INSPECTION_COMPLETED | CANCELLED | Customer or Technician |
| QUOTATION_SENT | CONFIRMED | Customer (approves valid quotation) |
| QUOTATION_SENT | QUOTATION_REJECTED | Customer (rejects quotation) |
| QUOTATION_SENT | CANCELLED | Customer or Technician |
| QUOTATION_REJECTED | QUOTATION_SENT | Technician (submits revised version) |
| QUOTATION_REJECTED | CANCELLED | Customer or Technician |
| CONFIRMED | IN_PROGRESS | Technician |
| CONFIRMED | CANCELLED | Customer or Technician |
| IN_PROGRESS | COMPLETED | Technician (customer confirms via `customer_confirmed_at`) |
| IN_PROGRESS | DISPUTED | Customer or Technician |
| DISPUTED | COMPLETED | Administrator (with recorded reason) |
| DISPUTED | CANCELLED | Administrator (with recorded reason) |

**All other transitions are invalid and will be rejected by the backend.**

---

## Important Database Constraints

| Table | Constraint |
|-------|-----------|
| `users` | `phone_number` UNIQUE |
| `users` | `email` UNIQUE (nullable — not required) |
| `customer_profiles` | `user_id` UNIQUE (one profile per user) |
| `technician_profiles` | `user_id` UNIQUE |
| `technician_services` | `(technician_id, service_id)` UNIQUE |
| `reviews` | `booking_id` UNIQUE (one review per booking) |
| `payments` | `booking_id` UNIQUE (one payment per booking) |
| `quotations` | `(booking_id, version)` UNIQUE |

---

## Indexes (Performance)

| Table | Indexed Columns |
|-------|----------------|
| `bookings` | `customer_id`, `technician_id`, `status`, `created_at` |
| `booking_status_history` | `booking_id`, `created_at` |
| `notifications` | `user_id`, `is_read`, `created_at` |
| `device_tokens` | `user_id`, `fcm_token` |
| `technician_service_areas` | `district`, `city` |
| `addresses` | `user_id` |

---

## Notes on Financial Data

- All monetary fields use `DECIMAL(12, 2)` — this supports values up to 9,999,999,999.99 NPR.
- **Never** use `FLOAT` or `DOUBLE` for monetary values.
- NPR has no subdivision in common use (no paisa), but we store 2 decimal places for forward compatibility.

---

## Future Schema Additions (Phase 2+)

| Table | Purpose |
|-------|---------|
| `supplier_profiles` | Supplier registration |
| `material_requests` | Customer requests for materials |
| `material_quotations` | Supplier responses |
| `projects` | Construction project management (Phase 4) |
| `project_milestones` | Milestone tracking |

These are **not implemented in Phase 1**. The schema above is designed to accommodate them without structural conflicts.
