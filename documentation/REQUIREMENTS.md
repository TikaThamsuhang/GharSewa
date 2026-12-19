# GHARSEWA — System Requirements
*Document version: 2.0 | 2026-12-17 | Managed Services Release (`DIRECT` Preserved)*

> [!NOTE]
> Requirement priority & status legend:
> - **M / S / C / F** = Must Have / Should Have / Could Have / Future
> - **Status:** ✅ Implemented | 🧪 Dev Demo Mode | 🗓️ Planned for Future

---

## 1. Platform Configuration & Business Model Control

| # | Feature | Priority | Status | Notes |
|---|---|---|---|---|
| CFG1 | Backend-controlled `PlatformConfiguration.active_business_model` (`MANAGED`, `DIRECT`, `HYBRID`) | M | ✅ Implemented | Initial default `MANAGED`; `HYBRID` reserved |
| CFG2 | Aggregate service availability (`AVAILABLE`, `LIMITED`, `UNAVAILABLE`) | M | ✅ Implemented | Computed from verified/active technicians, offerings, areas, schedules, leave & overlapping bookings |
| CFG3 | Preserved `DIRECT` marketplace workflows | M | ✅ Implemented | Gated in `MANAGED` mode; intact for future re-activation |
| CFG4 | Support contact configuration (`support_phone`, `support_whatsapp`: `+9779810742182`) & Payment QR/instructions | M | ✅ Implemented | Served via `GET /api/v1/config/` & editable by Admin (multipart QR upload) |

---

## 2. Authentication & Roles

| # | Feature | Priority | Status | Notes |
|---|---|---|---|---|
| A1 | Register with Nepalese phone (`+977...`), optional email & password | M | ✅ Implemented | `CUSTOMER` or `TECHNICIAN` self-registration |
| A2 | Phone OTP verification (`phone_verified`), resend cooldown & lockout | M | ✅ Implemented | Console OTP in dev; live SMS gateway 🗓️ Planned for Future |
| A3 | JWT access + refresh tokens (`POST /auth/login/`, `/token/refresh/`, `/logout/`) | M | ✅ Implemented | Refresh token blacklisting supported |
| A4 | Profile editing + circular profile photo cropper (zoom/pan/preview) | S | ✅ Implemented | Stored via `PATCH /auth/me/` |
| A5 | Dedicated `CUSTOMER_SUPPORT` role provisioned by Admin | M | ✅ Implemented | Restricted operational permissions (`ADMIN` provisions via `/admin/support-users/`) |

---

## 3. Customer Features (`MANAGED` & Preserved `DIRECT`)

| # | Feature | Priority | Status | Notes |
|---|---|---|---|---|
| C1 | Browse categories & services; aggregate availability in `MANAGED` mode | M | ✅ Implemented | Individual technician identity hidden in `MANAGED` mode |
| C2 | Submit service request (Problem Name, Urgency, Notes, Date/Time, Photos, Address, Map Pin) | M | ✅ Implemented | Enters Support queue with Managed confirmation copy |
| C3 | Review itemized Price Estimates (Approve / Request Changes / Decline) | M | ✅ Implemented | Dedicated customer-friendly Price Estimate terminology |
| C4 | View Before & After work photos during `WORK_SUBMITTED`, `AWAITING_PAYMENT` & `COMPLETED` | M | ✅ Implemented | Full-screen zoomable photo viewer preserved after completion |
| C5 | Online Payment before `COMPLETED` (`Payment` status separate from `Booking` status) | M | 🧪 Dev Demo Mode | Selectable simulated `eSewa`/`Khalti`/`Bank Transfer`/`Demo`; live merchant gateways 🗓️ Planned for Future |
| C6 | Confirm completion, submit 1–5 star rating/review, raise complaint/dispute | M | ✅ Implemented | Review gated by completed status |
| C7 | Direct technician search & selection (`DIRECT` mode) | M | ✅ Implemented (Gated) | Accessible only when `ACTIVE_BUSINESS_MODEL = DIRECT` |

---

## 4. Customer Support Features (`CUSTOMER_SUPPORT`)

| # | Feature | Priority | Status | Notes |
|---|---|---|---|---|
| SUP1 | Operational Queue (`All`, `Mine`, `Unclaimed`) & live status counts | M | ✅ Implemented | Web (`/support`) and Flutter (`/support`) |
| SUP2 | Booking Claim / Release / Takeover with `409` concurrency ownership guard | M | ✅ Implemented | `POST /bookings/{id}/claim/` |
| SUP3 | Create bookings on customers' behalf (`PHONE`, `WHATSAPP`, `SUPPORT_CREATED`) | M | ✅ Implemented | `POST /bookings/support-create/` |
| SUP4 | View & match eligible verified technicians (skills, area, Mon–Sun schedule, conflicts) | M | ✅ Implemented | `GET /bookings/{id}/eligible-technicians/` |
| SUP5 | Assign & replace technicians + record technician Accept/Decline | M | ✅ Implemented | Revokes unassigned technician access immediately |
| SUP6 | Log WhatsApp / Phone call / internal coordination records in official GHARSEWA history | M | ✅ Implemented | `POST /bookings/{id}/support-note/` |
| SUP7 | Create/edit Price Estimates, send to customer & record offline WhatsApp/Phone approval/rejection | M | ✅ Implemented | Change orders supported for approved scope updates |
| SUP8 | Schedule inspections/appointments, Start/Complete Work, upload Customer/Before/After photos with source attribution, share Payment QR & record dev Demo Payments, Place On Hold / Resume, log complaints & escalate disputes | M | ✅ Implemented | Cannot verify technicians, change config/commission, or authorize payouts |

---

## 5. Technician Features (`TECHNICIAN`)

| # | Feature | Priority | Status | Notes |
|---|---|---|---|---|
| T1 | Register & submit citizenship/NID verification document (private storage) | M | ✅ Implemented | Admin-only document view & decision logs |
| T2 | Manage offered services (Add/Edit/Delete with price range), service areas & Mon–Sun working schedule + unavailable leave | M | ✅ Implemented | Used for Support matching & aggregate availability |
| T3 | Receive assigned jobs (exact address & coordinates revealed only after acceptance in `MANAGED` mode) | M | ✅ Implemented | Prevents pre-assignment customer info exposure |
| T4 | Prepare full-page itemized Price Estimates with Review & Confirm step (optional message allowed) | M | ✅ Implemented | Supports `QUOTE_REQUIRED` and `INSPECTION_FIRST` |
| T5 | Upload Before & After work photos and submit completed work for review | M | ✅ Implemented | Does not mark booking `COMPLETED` until customer review + verified online payment |
| T6 | View 95% Net Earnings (`5%` commission ledger), manage Bank/eSewa/Khalti payout preferences & track Monday payouts | M | ✅ Implemented | Automatic `TechnicianEarning` creation when eligible payment succeeds |

---

## 6. Administrator Features (`ADMIN`)

| # | Feature | Priority | Status | Notes |
|---|---|---|---|---|
| AD1 | Verify, reject, or suspend technicians with private ID document preview & audit log | M | ✅ Implemented | |
| AD2 | Manage service categories & services, provision Support accounts, suspend/reactivate users | M | ✅ Implemented | |
| AD3 | Configure active business model, commission % (default `5.00%`), `commission_basis` (`FULL_AMOUNT` vs `LABOUR_ONLY`), Support contacts | M | ✅ Implemented | |
| AD4 | Generate Monday `WeeklyPayout` batches, process, authorize & mark `PAID` (reference required) or `FAILED` | M | ✅ Implemented | CLI command `generate_weekly_payouts` + Portal UI |
| AD5 | Resolve escalated disputes, process partial/full payment refunds, moderate reviews & inspect immutable audit logs | M | ✅ Implemented | |

---

## 7. Planned for Future Releases

- Live merchant gateway onboarding & server verification for **eSewa** & **Khalti** (`ENABLE_DEMO_PAYMENTS=False`).
- Live Firebase FCM production push delivery (`FIREBASE_CREDENTIALS_PATH` + device push testing) and production SMS OTP provider.
- Selective **HYBRID** mode routing policies.
- Multi-language (**Nepali** UI localization) & expanded city operations beyond Ghorahi, Dang.
