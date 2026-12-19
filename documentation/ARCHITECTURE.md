# GHARSEWA — System Architecture
*Document version: 2.0 | 2026-12-17 | Managed Services Release*

---

## Overview

GHARSEWA uses a **modular monolithic Django REST backend** serving three client applications over a versioned `/api/v1/` REST API backed by PostgreSQL:

```mermaid
flowchart TD
    subgraph Clients["Frontend Clients"]
        M["Flutter Mobile App\n(Customer / Tech / Support / Admin)"]
        AP["React Admin Portal\n(admin_portal/: ADMIN only)"]
        SP["React Support Portal\n(support_portal/: CUSTOMER_SUPPORT)"]
        CW["React Customer Web\n(customer_web/: Managed / Direct)"]
    end

    subgraph API["Backend — Django REST Framework"]
        V1["REST API v1\n/api/v1/"]
        D["Django Admin\n/admin/"]
    end

    subgraph Services["Data & Infrastructure"]
        PG["PostgreSQL 17\nPrimary Database"]
        ST["Local / Private Storage\nPublic Media & Private ID Docs"]
        PAY["Payment Providers\nDemoPaymentProvider (Dev Only)"]
        FCM["Firebase FCM\n(Planned for Live Push)"]
    end

    M -- HTTPS + JWT --> V1
    AP -- HTTPS + JWT --> V1
    SP -- HTTPS + JWT --> V1
    CW -- HTTPS + JWT --> V1
    V1 --> PG
    V1 --> ST
    V1 --> PAY
    V1 -.-> FCM
    D --> PG
```

---

## Core Operational Principle: Support Coordination + GHARSEWA Official Record

In `ACTIVE_BUSINESS_MODEL = MANAGED`:
1. **Communication channel:** Customers and technicians communicate directly with GHARSEWA Customer Support via ordinary **WhatsApp** or **Phone calls** (`+977 9810742182`; no automated WhatsApp Business API or peer-to-peer chat).
2. **Official system of record & audit integrity:** Support operates the full Managed booking lifecycle inside `support_portal/`. Every recorded decision distinguishes **`decision_maker`** (actual Customer/Technician/Support/Admin), **`recorded_by`** (who entered it in GHARSEWA), **`communication_channel`** (`APP`/`WEB`/`WHATSAPP`/`PHONE`/`IN_PERSON`/`INTERNAL`), and **`decision_timestamp`**. Attachments distinguish **`provided_by`**, **`uploaded_by`**, and **`source_channel`**.
3. **View-focused apps (`MANAGED` mode):** Customer Web/Mobile and Technician Mobile present live read-only status, estimates, recorded decisions, uploaded photos, Payment Instructions/QR, and Support WhatsApp/Call links without forcing operational buttons. All `DIRECT` mode operational workflows remain preserved behind `business_model == DIRECT`.
4. **Concurrent ownership protection:** Support officers claim bookings (`POST /api/v1/bookings/{id}/claim/`). If another Support user attempts a mutation without taking over, the backend returns HTTP `409 Conflict` (`SUPPORT_OWNERSHIP_CONFLICT`). `ADMIN` bypasses ownership locks.

---

## Django Application Responsibilities

| App | Responsibility |
|---|---|
| `common` | `TimeStampedModel`, Nepalese `+977` phone validation, `/api/v1/health/`, `/api/v1/config/`, DRF permission classes (`IsCustomerRole`, `IsTechnicianRole`, `IsSupportRole`, `IsSupportOrAdminRole`, `IsAdminRole`), standardized JSON error envelope |
| `accounts` | Custom `User` model (`CUSTOMER`, `TECHNICIAN`, `CUSTOMER_SUPPORT`, `ADMIN`), phone OTP verification, JWT auth & refresh blacklisting, profile picture management |
| `customers` | `CustomerProfile` & soft-deletable `Address` book with lat/lng coordinates |
| `technicians` | `TechnicianProfile`, private citizenship/NID storage & `TechnicianVerificationLog`, `TechnicianService`, `TechnicianServiceArea`, `TechnicianWorkingSchedule` (Mon–Sun), `TechnicianUnavailablePeriod` |
| `services` | Admin-managed `ServiceCategory`, `Service`, and real-time `ServiceAggregateAvailabilityView` (`AVAILABLE`, `LIMITED`, `UNAVAILABLE`) |
| `bookings` | `Booking` (`MANAGED` & `DIRECT`, `APP`/`PHONE`/`WHATSAPP`/`SUPPORT_CREATED`), `BookingActivityLog` (including WhatsApp/Phone comms logs), `BookingAttachment` (problem/before/after photos), eligible technician matching & privacy-masked serializers |
| `quotations` | Versioned itemized `Quotation` ("Price Estimate") with `DRAFT`, `PENDING`, `APPROVED`, `REJECTED`, `EXPIRED`, `approval_channel` (`APP`/`WHATSAPP`/`PHONE`), `is_change_order`, and offline support recording |
| `payments` | Provider-independent `Payment` initiation/verification (`DemoPaymentProvider` for dev `DEMO`/`ESEWA`/`KHALTI`/`BANK_TRANSFER`), idempotency keys, HMAC-verified demo references, refunds, `TechnicianPayoutMethod`, `TechnicianEarning` (`5%` configurable commission), `WeeklyPayout` batches + `generate_weekly_payouts` command |
| `reviews` | Customer 1–5 star reviews on completed jobs + Admin visibility moderation + rating recalculation |
| `complaints` | Customer & Support-logged complaints (`OPEN`, `IN_REVIEW`, `RESOLVED`, `CLOSED`) + Admin-only resolution |
| `notifications` | In-app notifications, unread counters & `DeviceToken` registration (`FCM` push delivery hook ready for credentials) |
| `admin_ops` | `PlatformConfiguration` (`MANAGED`/`DIRECT`/`HYBRID`, commission % & basis, support contacts), `AdminAuditLog`, Support user provisioning, operational stats, catalog/user/review/moderation APIs |

---

## Booking Lifecycle State Machine

`Booking` enforces server-side state transitions for both `MANAGED` and preserved `DIRECT` modes:

```mermaid
stateDiagram-v2
    [*] --> REQUESTED : Request created (App / Phone / WhatsApp)

    %% Managed Assignment Path
    REQUESTED --> TECHNICIAN_ASSIGNED : Support assigns verified technician
    TECHNICIAN_ASSIGNED --> TECHNICIAN_ACCEPTED : Tech accepts / Support records
    TECHNICIAN_ASSIGNED --> TECHNICIAN_DECLINED : Tech declines -> Support reassigns
    TECHNICIAN_DECLINED --> TECHNICIAN_ASSIGNED : Support assigns replacement

    %% Preserved Direct Path
    REQUESTED --> ACCEPTED : Technician accepts (DIRECT mode)
    REQUESTED --> REJECTED : Technician rejects (DIRECT mode)

    %% Inspection & Price Estimate Flow
    TECHNICIAN_ACCEPTED --> INSPECTION_SCHEDULED : INSPECTION_FIRST scheduled
    ACCEPTED --> INSPECTION_SCHEDULED : INSPECTION_FIRST scheduled
    INSPECTION_SCHEDULED --> INSPECTION_COMPLETED : Inspection finished

    TECHNICIAN_ACCEPTED --> ESTIMATE_RECEIVED : Tech submits Draft Estimate (MANAGED)
    INSPECTION_COMPLETED --> ESTIMATE_RECEIVED : Tech submits Draft Estimate (MANAGED)
    ESTIMATE_RECEIVED --> AWAITING_CUSTOMER_APPROVAL : Support sends Estimate to Customer
    TECHNICIAN_ACCEPTED --> AWAITING_CUSTOMER_APPROVAL : Support creates & sends Estimate
    ACCEPTED --> QUOTATION_SENT : Tech sends Estimate (DIRECT)
    QUOTATION_SENT --> AWAITING_CUSTOMER_APPROVAL : Equivalent customer review

    AWAITING_CUSTOMER_APPROVAL --> CONFIRMED : Approved (App / WhatsApp / Phone)
    QUOTATION_SENT --> CONFIRMED : Customer approves
    INSPECTION_COMPLETED --> CONFIRMED : Direct agreement approved
    AWAITING_CUSTOMER_APPROVAL --> QUOTATION_REJECTED : Customer declines
    QUOTATION_REJECTED --> AWAITING_CUSTOMER_APPROVAL : Revised Estimate sent
    QUOTATION_REJECTED --> QUOTATION_SENT : Revised Estimate (DIRECT)

    %% Execution, Review, Payment & Completion
    CONFIRMED --> IN_PROGRESS : Technician starts work
    IN_PROGRESS --> WORK_SUBMITTED : Before/After photos + work submitted
    WORK_SUBMITTED --> AWAITING_PAYMENT : Customer reviews work -> Payment required
    AWAITING_PAYMENT --> COMPLETED : Backend verifies online payment PAID

    %% Holds, Cancellation & Disputes
    REQUESTED --> ON_HOLD : Support places on hold
    IN_PROGRESS --> ON_HOLD : Support places on hold
    ON_HOLD --> REQUESTED : Support resumes prior status
    IN_PROGRESS --> DISPUTED : Issue raised
    WORK_SUBMITTED --> DISPUTED : Issue raised
    DISPUTED --> COMPLETED : Admin resolves
    DISPUTED --> CANCELLED : Admin resolves
```

---

## Security & Privacy Rules

1. **Managed Mode Anonymity:** Before `WORK_SUBMITTED`/`COMPLETED` or as configured per stage, `BookingCustomerSerializer` strips individual technician personal info (`technician_id`, phone, private profile) in `MANAGED` mode.
2. **Technician Address Protection:** Unassigned technicians cannot read any bookings; assigned technicians only receive exact street coordinates and customer phone once assignment is accepted.
3. **Private Verification Docs:** Technician NID/citizenship files live under `PRIVATE_STORAGE_ROOT` and require `IsAdminRole` via `/api/v1/technicians/{id}/id-document/`.
4. **Demo Payment Safeguard:** `ENABLE_DEMO_PAYMENTS=False` blocks simulated `DEMO`/`ESEWA`/`KHALTI`/`BANK_TRANSFER` checkout endpoints (`503`/`403`) in production, ensuring demo payments can never complete real production bookings.
