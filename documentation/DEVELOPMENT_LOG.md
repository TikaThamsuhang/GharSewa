# GHARSEWA — Development Log
*Last updated: 2026-11-27*

---

## Log Format

Each entry records:
- Date and session
- Work completed
- Files created or modified
- Commands executed
- Tests performed
- Issues found
- Next steps

---

## Session 001 — 2026-11-27 | Project Discovery & Setup

### Work Completed

- ✅ Read and understood the GHARSEWA master project brief.
- ✅ Performed full environment inspection (Step 1).
- ✅ Established directory structure (Step 2).
- ✅ Initialised Git repository.
- ✅ Created core documentation files.

### Environment Findings

| Component | Version | Status |
|-----------|---------|--------|
| OS | Windows 10 (10.0.19045) | ✅ |
| Python | 3.11.5 (Anaconda) | ✅ |
| Django | 5.2.8 | ✅ |
| DRF | 3.15.2 | ✅ |
| PostgreSQL | 17.4 | ✅ Running |
| psycopg2 | — | ❌ To install |
| Flutter | — | ❌ To install |
| Git | 2.40.1 | ✅ |

### Files Created

- `README.md`
- `.gitignore`
- `documentation/PROJECT_OVERVIEW.md`
- `documentation/REQUIREMENTS.md`
- `documentation/ARCHITECTURE.md`
- `documentation/DATABASE_DESIGN.md`
- `documentation/SETUP_GUIDE.md`
- `documentation/API_DOCUMENTATION.md`
- `documentation/DEVELOPMENT_LOG.md`

### Commands Executed

```
# PostgreSQL added to Windows user PATH
# Git repository initialised
# Directory structure created
```

### Issues

- psycopg2 not installed (will install during backend setup)
- Flutter not installed (will install before mobile development)
- psql not in PATH (resolved — added PostgreSQL\17\bin to user PATH)

### Next Steps

1. Present MVP requirements document for review.
2. Present database ER diagram for review.
3. Present system architecture for review.
4. Set up Python venv and install backend dependencies.
5. Initialise Django project with custom User model.

---

## Session 002 — 2026-12-04 | Blueprint Finalisation & Django Foundation (Stage A)

### Business Rules Locked In

- **Technician verification:** `PENDING_VERIFICATION`, `VERIFIED`, `REJECTED`, `SUSPENDED` — admin approval required before public visibility or bookings.
- **Booking types:** `QUOTE_REQUIRED`, `INSPECTION_FIRST`.
- **Booking statuses:** `REQUESTED`, `ACCEPTED`, `INSPECTION_SCHEDULED`, `QUOTATION_SENT`, `QUOTATION_REJECTED`, `CONFIRMED`, `IN_PROGRESS`, `COMPLETED`, `CANCELLED`, `REJECTED`, `DISPUTED`.
- **User accounts:** Nepalese mobile number required (`+977...` E.164), email optional, `phone_verified` required for activation.

### Work Completed

- ✅ Updated `DATABASE_DESIGN.md`, `REQUIREMENTS.md`, and `ARCHITECTURE.md` with finalized rules.
- ✅ Created `backend/.venv` (Python 3.11.5) and installed pinned packages (`Django 5.2.20`, `DRF 3.16.1`, `SimpleJWT 5.5.1`, `psycopg2-binary 2.9.13`, `django-environ`, `django-cors-headers`, `django-filter`, `Pillow`, `drf-spectacular`, `coverage`).
- ✅ Created Django project skeleton (`config/settings/{base,development,production}.py`, `config/urls.py`, `.env.example`, `.env`).
- ✅ Created `common/` utilities (`TimeStampedModel`, Nepalese phone validator/normalizer, standard response envelope, custom exception handler, role permissions, `/api/v1/health/`).
- ✅ Created custom `User` model (`apps/accounts/models.py`) and initial migration (`0001_initial.py`).
- ✅ Added foundation unit & API tests (`tests/test_foundation.py`).
- ✅ Created PostgreSQL database `gharsewa` and ran `python manage.py migrate` cleanly.
- ✅ Ran `python manage.py test -v 2` — 7/7 tests passed against PostgreSQL.
- ✅ Verified live `GET /api/v1/health/` (200 OK) and `GET /api/v1/docs/` (200 OK).

### Next Steps (Stage B)

- Implement `accounts` authentication & OTP verification endpoints (`register`, `verify-phone`, `resend-otp`, `login`, `token/refresh`, `logout`, `me`, `password/change`) with full tests.

---

## Session 003 — 2026-12-04 | Accounts Authentication & Phone OTP (Stage B)

### Work Completed

- ✅ Added `ServiceError` domain exception support in `common/exceptions.py`.
- ✅ Added `PhoneOTP` model (`apps/accounts/models.py`) + migration `0002_phoneotp.py` (hashed 6-digit OTPs, 10-minute expiry, 5-attempt lockout, 60-second resend cooldown).
- ✅ Implemented `apps/accounts/services.py` (`register_user`, `verify_phone_otp`, `resend_verification_otp`, `authenticate_user`, `logout_user`, `change_user_password`).
- ✅ Implemented serializers, thin API views, and `/api/v1/auth/` routes (`register`, `verify-phone`, `resend-otp`, `login`, `token/refresh`, `logout`, `me`, `password/change`).
- ✅ Added 12 auth & security tests in `backend/tests/test_accounts.py` covering OTP hashing, verification, lockout, cooldown, unverified/suspended login blocks, JWT rotation/blacklisting, role escalation prevention, and password change.
- ✅ Updated `API_DOCUMENTATION.md`.

### Tests Performed

- `python manage.py migrate` — applied `accounts.0002_phoneotp` cleanly.
- `python manage.py test -v 2` — **19/19 tests passed** in `17.109s`.

### Next Steps (Stage C)

- Implement `customers` (CustomerProfile, Addresses), `services` (Admin-managed ServiceCategory, Service), and `technicians` (TechnicianProfile with `verification_status`, ID document upload, service areas, TechnicianService offerings) with strict `VERIFIED`-only public visibility.

---

## Session 004 — 2026-12-04 | Blueprint Refinements & Stage C (`services`, `customers`, `technicians`)

### Work Completed

- ✅ Incorporated booking & verification refinements into `DATABASE_DESIGN.md`, `ARCHITECTURE.md`, and `REQUIREMENTS.md` (`INSPECTION_COMPLETED`, direct price agreement fields, `Quotation` cost breakdown + `valid_until` + `version`, private ID document storage, and activity/verification audit logs).
- ✅ Implemented `services` app (`ServiceCategory`, `Service`, public endpoints, Django Admin) + idempotent `seed_categories` command seeding the 9 Ghorahi categories and 29 starter services.
- ✅ Implemented `customers` app (`CustomerProfile` auto-created via signal, private `Address` CRUD with soft-delete and single-default handling).
- ✅ Implemented `technicians` app (`TechnicianProfile`, `TechnicianVerificationLog`, `TechnicianService`, `TechnicianServiceArea`) with private `PRIVATE_STORAGE_ROOT` ID document storage (`common/storage.py`), admin-only ID access, rejection resubmission, suspension, and strict `VERIFIED`-only public discovery.
- ✅ Added 5 comprehensive integration & security tests in `backend/tests/test_stage_c.py`.
- ✅ Updated `API_DOCUMENTATION.md`.

### Tests Performed

- `python manage.py migrate` — applied `customers.0001_initial`, `services.0001_initial`, `technicians.0001_initial`.
- `python manage.py seed_categories` — seeded 9 categories and 29 services.
- `python manage.py spectacular --validate` — 0 errors, 0 warnings.
- `python manage.py test -v 2` — **24/24 tests passed** in `25.721s`.

### Next Steps (Stage D)

- Implement `bookings` and `quotations` apps (`QUOTE_REQUIRED` & `INSPECTION_FIRST`, `INSPECTION_COMPLETED`, direct price agreements, `Quotation` breakdown + versioning + expiry, strict state transitions, `BookingActivityLog`, and admin dispute resolution).

---

## Session 005 — 2026-12-04 | Marketplace Engine: Bookings & Quotations (Stage D)

### Work Completed

- ✅ Added IDE Python path config (`pyrightconfig.json`, `.vscode/settings.json`).
- ✅ Implemented `bookings` app (`Booking`, `BookingActivityLog`, `BookingAttachment`) supporting `QUOTE_REQUIRED` & `INSPECTION_FIRST`, `INSPECTION_COMPLETED`, direct price agreement proposal + customer approval, strict backend state machine validation, attachment validation, and admin-only dispute resolution (`COMPLETED` / `CANCELLED` with reason).
- ✅ Implemented `quotations` app (`Quotation`) with itemized breakdown (`labour_cost`, `material_cost`, `additional_cost`, `total_amount`), immutable `version` history, `valid_until` expiry enforcement, and `customer_response_at` tracking.
- ✅ Added full API endpoints under `/api/v1/bookings/` and `/api/v1/bookings/{booking_id}/quotations/` + Django Admin inlines.
- ✅ Added Stage D workflow & security tests (`backend/tests/test_stage_d.py`) and updated `API_DOCUMENTATION.md`.

### Tests Performed

- `python manage.py migrate` — applied `bookings.0001_initial`, `quotations.0001_initial`.
- `python manage.py spectacular --validate` — 0 errors, 0 warnings.
- `python manage.py test -v 2` — **28/28 tests passed** in `39.671s`.

### Next Steps (Stage E)

- Implement `reviews`, `complaints`, `payments` (cash/manual confirmation with idempotency), and `notifications` (in-app notifications + `DeviceToken` registration) with full tests.

---

## Session 006 — 2026-12-04 | Trust, Payments & Notifications (Stage E)

### Work Completed

- ✅ Implemented `notifications` app (`Notification`, `DeviceToken`, `/api/v1/auth/device-token/`, `/api/v1/notifications/*`) and wired notification hooks into booking, quotation, technician verification, review, complaint, and payment workflows.
- ✅ Implemented `reviews` app (`Review`) enforcing confirmed completion before review, one review per booking, admin visibility moderation, and automatic `TechnicianProfile.average_rating` / `total_reviews` recalculation.
- ✅ Implemented `complaints` app (`Complaint`) with customer submission isolation and admin resolution workflow.
- ✅ Implemented `payments` app (`Payment`) with admin manual cash confirmation, atomic row locking, and `idempotency_key` duplicate-processing protection.
- ✅ Added Stage E integration & security tests (`backend/tests/test_stage_e.py`) and updated `API_DOCUMENTATION.md`.

### Tests Performed

- `python manage.py migrate` — applied `complaints.0001_initial`, `notifications.0001_initial`, `payments.0001_initial`, `reviews.0001_initial`.
- `python manage.py spectacular --validate` — 0 errors, 0 warnings.
- `python manage.py test -v 2` — **32/32 tests passed** in `51.032s`.

### Next Steps (Stage F)

- Install and verify Flutter SDK (`flutter doctor`), then build the `mobile_app/` Flutter + Riverpod + GoRouter + Dio foundation connected to `/api/v1/`.

---

## Session 007 — 2026-12-04 | UI/UX Design System & Flutter Foundation (Stage F)

### Work Completed

- ✅ Verified Flutter 3.50.1 + Dart 3.14.0 + Android SDK 37.0.0 (`flutter doctor -v` — 0 issues).
- ✅ Documented GHARSEWA UI/UX Design System & Customer/Technician User Flows (`documentation/UI_UX_DESIGN_SYSTEM.md`).
- ✅ Initialised `mobile_app/` (`gharsewa_app`) with `flutter_riverpod`, `go_router`, `dio`, `flutter_secure_storage`, `freezed`, and `json_serializable`.
- ✅ Built core theme (`AppColors`, `AppSpacing`, `AppTheme`), `TokenStorage`, `ApiClient` (JWT bearer + 401 refresh interceptor), `ApiException` envelope parser, `UserModel` (Freezed), and reusable UI widgets (`GharSewaButton`, `GharSewaTextField`, `AppStatusBadge`, `VerifiedBadge`, `AsyncStateView`).
- ✅ Built GoRouter role-based auth flow (`LoginScreen` with live `/health/` indicator, `RegisterScreen` with Customer/Technician selector, `VerifyPhoneScreen` OTP flow) and initial `CustomerHomeScreen` & `TechnicianDashboardScreen` shells.

### Tests Performed

- `dart run build_runner build` — generated Freezed/JSON serialization cleanly.
- `flutter analyze` — **0 issues found**.
- `flutter test` — **3/3 tests passed**.

### Next Steps (Stage G)

- Build the full Customer mobile features (`Services` & `Verified Technician` search/filter, `Technician Public Profile`, `Addresses` CRUD, `Create Booking` for `QUOTE_REQUIRED`/`INSPECTION_FIRST`, `Quotation` breakdown + approve/reject, `Direct Agreement` approval, `Confirm Completion`, `Review` & `Complaint` submission).

---

## Session 008 — 2026-12-04 | Customer Mobile Flows (Stage G)

### Work Completed

- ✅ Added typed Customer domain models (`customer_models.dart`) and full API repository (`customer_repository.dart`).
- ✅ Built Verified Technician search & category/availability filtering (`TechnicianSearchView`) and public technician profile + reviews (`TechnicianProfileScreen`).
- ✅ Built Ghorahi saved addresses CRUD (`AddressesScreen` with ward/tole support and default switching).
- ✅ Built `CreateBookingScreen` supporting `QUOTE_REQUIRED` and `INSPECTION_FIRST`, address selection, and preferred date/time picker.
- ✅ Built `CustomerBookingsTab`, `BookingDetailScreen` (itemized quotation cost breakdown, approve/reject quote, direct price agreement approval, confirm completion, 1–5 star review, complaint submission, dispute/cancel, and activity history timeline), and `NotificationsScreen`.
- ✅ Wired all Customer routes in `app_router.dart` and `CustomerHomeScreen`.

### Tests Performed

- `flutter analyze` — **0 issues found**.
- `flutter test` — **5/5 tests passed**.

### Next Steps (Stage H)

- Build the full Technician mobile flows (`TechnicianDashboardScreen`, ID document upload/resubmission, Services & Areas management, Incoming Requests, Inspection scheduling/completion, Quotation submission/revision, Direct Agreement proposal, Work Start/Complete, and Earnings summary).

---

## Session 009 — 2026-12-04 | Technician Mobile Flows & MVP Completion (Stage H)

### Work Completed

- ✅ Added `file_picker` (`13.4.1`) for cross-platform citizenship/NID document uploads and before/after job photos.
- ✅ Built Technician domain models (`technician_models.dart`) and `TechnicianRepository` (`technician_repository.dart`).
- ✅ Built `TechnicianVerificationScreen` (upload/resubmit JPG/PNG/PDF identity documents + audit log timeline), `TechnicianServicesAndAreasTab` (offered services + Ghorahi/Dang service areas), and `TechnicianEarningsScreen` (confirmed `NPR` earnings & payment records).
- ✅ Built `TechnicianRequestsTab` and `TechnicianBookingDetailScreen` supporting Accept/Reject, Schedule & Complete Inspection (`INSPECTION_FIRST`), Propose Direct Price Agreement, Submit/Revise Itemized Quotation (`labour_cost` + `material_cost` + `additional_cost` + `valid_until`), Start/Complete Work, Before/After photo uploads, Cancel/Dispute, and Activity History timeline.
- ✅ Updated `TechnicianDashboardScreen` (availability switch independent of verification status, bio/experience edit, navigation links) and `app_router.dart`.

### Tests Performed

- `flutter analyze` — **0 issues found** (`5.3s`).
- `flutter test` — **6/6 tests passed**.

### Phase 1 MVP Status

- **Backend (`backend/`):** All 10 modular Django apps + PostgreSQL migrations + OpenAPI docs complete.
- **Mobile (`mobile_app/`):** Customer and Technician roles connected end-to-end to `/api/v1/`.
- **Next:** Manual end-to-end testing on Android Emulator / Chrome against local Django + PostgreSQL, configuring Firebase FCM credentials when ready for push notifications, and preparing Ghorahi pilot launch.

---

## Session 010 — 2026-12-04 | Dedicated Admin Portal Backend APIs (`admin_ops` — Part 1)

### Work Completed

- ✅ Created `apps/admin_ops/` (`AdminAuditLog` model + migration `0001_initial.py`, service layer, serializers, views, URLs, and Django Admin registration).
- ✅ Implemented `/api/v1/admin/` endpoints strictly gated by `IsAdminRole`: operational stats, users list + suspend/reactivate with reason & audit log, full technician queue, categories & services CRUD, quotation monitoring, review visibility moderation (auto-recalculating technician ratings), and audit/verification logs.
- ✅ Added automated tests in `backend/tests/test_admin_ops.py` covering RBAC blocking (`403` for customers/technicians), KPI accuracy, self-suspension guard, catalog management, review moderation, and audit log generation.
- ✅ Updated `API_DOCUMENTATION.md`.

### Tests Performed

- `python manage.py migrate` — applied `admin_ops.0001_initial` cleanly.
- `python manage.py spectacular --validate` — 0 errors (2 enum naming warnings).
- `python manage.py test -v 2` — **36/36 tests passed** in `57.568s`.

### Next Steps (Admin Portal Part 2)

- Build `admin_portal/` using React + TypeScript + Vite + Tailwind CSS + TanStack Query connected to `/api/v1/admin/*` and existing admin endpoints.











---

## Session 011 — 2026-12-04 (Dedicated Admin Portal — Part 2)

### Completed
- Scaffolded `admin_portal/` using Vite (`react-ts`), Tailwind CSS v4 (`@tailwindcss/vite`), TanStack Query, React Router v7, Axios, and Lucide React icons.
- Implemented typed API client (`src/api/client.ts`, `src/api/adminApi.ts`, `src/types/admin.ts`) with JWT access/refresh persistence, automatic 401 refresh interceptor, error normalization, and `ADMIN`-role authentication enforcement (`src/auth/AuthContext.tsx`).
- Built shared layout and UI components (`src/components/Layout.tsx`, `src/components/ui.tsx`, `src/pages/LoginPage.tsx`).
- Implemented all 8 operational modules under `src/pages/`:
  - `DashboardPage.tsx`: Live operational stats and action queues across users, technicians, bookings, complaints, and confirmed NPR revenue.
  - `TechniciansPage.tsx`: Verification queue filtering/search, secure authenticated ID document blob preview modal (image & PDF), and Approve / Reject / Suspend actions with mandatory reason validation.
  - `BookingsPage.tsx`: Booking filter views, activity timeline modal, `DISPUTED` booking resolution (`COMPLETED` / `CANCELLED` with required reason), and deterministic idempotent cash payment confirmation.
  - `CatalogPage.tsx`: Service Categories and Services management modals (create, edit, reorder, activate/deactivate).
  - `UsersPage.tsx`: Role/active filters, search, and account suspension/reactivation modal with audit reasons.
  - `ComplaintsPage.tsx`: Complaint inspection and `IN_REVIEW` / `RESOLVED` / `CLOSED` resolution workflow.
  - `QuotationsPaymentsPage.tsx`: Versioned quotations ledger and payments table.
  - `ReviewsAuditPage.tsx`: Customer review visibility moderation alongside immutable `AdminAuditLog` and `TechnicianVerificationLog` tables.
- Updated root `.gitignore` (`node_modules/`, `admin_portal/dist/`, `admin_portal/.vite/`), `README.md`, and `documentation/SETUP_GUIDE.md`.

### Verified
- `admin_portal`: `npm run lint` passed (0 errors, 1 Fast-Refresh warning on `AuthContext.tsx`).
- `admin_portal`: `npm run build` (`tsc -b && vite build`) exited 0 and generated `dist/`.

---

## Session 012 — 2026-12-17 | Managed Services Model, Support Operations, Demo Online Payments & Weekly Payouts

### Business Model & Architecture Completed

- **Backend Business Model Control (`ACTIVE_BUSINESS_MODEL = MANAGED`):**
  - Added `PlatformConfiguration` (`apps/admin_ops/models.py`, `/api/v1/config/`, `/api/v1/admin/config/`) managing `active_business_model` (`MANAGED`, `DIRECT`, `HYBRID` reserved), `commission_rate_percent` (default `5.00%`), configurable `commission_basis` (`FULL_AMOUNT` vs `LABOUR_ONLY`), `payout_day_of_week` (`MONDAY`), and Support Phone/WhatsApp lines.
  - Preserved all `DIRECT` marketplace routes and flows cleanly for future activation (`DIRECT` gated in `MANAGED` mode).
- **Dedicated `CUSTOMER_SUPPORT` Role & Concurrency Ownership:**
  - Restricted operational Support endpoints under `/api/v1/bookings/` (`support-dashboard`, `support-create`, `claim`, `support-note`, `support-edit`, `eligible-technicians`, `assign-technician`, `confirm-appointment`, `hold`, `resume`, `quotations/{id}/send`, offline approval/rejection) plus Support complaint logging (`POST /bookings/{id}/complaint/`).
  - Enforced `409 Conflict` (`SUPPORT_OWNERSHIP_CONFLICT`) when a booking claimed by another Support officer is modified without `claim` takeover (`ADMIN` bypasses ownership locks).
  - Enforced technician privacy in `MANAGED` mode (anonymized technician identity in customer responses) and post-acceptance address/coordinate gating for technicians.
- **Technician Schedules, Earnings (5% Commission) & Monday Weekly Payouts:**
  - Added `TechnicianWorkingSchedule` (Mon–Sun) and `TechnicianUnavailablePeriod` models + `/technicians/schedules/` & `/technicians/unavailable-periods/` endpoints driving `GET /services/{id}/availability/` (`AVAILABLE` / `LIMITED` / `UNAVAILABLE`).
  - Added `TechnicianPayoutMethod` (`BANK`/`ESEWA`/`KHALTI`), `TechnicianEarning` (`5%` platform commission deduction -> `95%` net earning), `WeeklyPayout` Mon–Sun Monday batches, Admin batch controls (`generate`, `process`, `mark-paid`, `mark-failed`), and `python manage.py generate_weekly_payouts`.
- **Dedicated Price Estimates, Before/After Photo Persistence & Demo Payment Flow:**
  - Standardized user-facing copy on **Price Estimate** and **Booking Type**.
  - Added `DemoPaymentProvider` (`apps/payments/providers.py`) supporting selectable simulated development methods (`DEMO`, `ESEWA`, `KHALTI`, `BANK_TRANSFER`) with HMAC-verified `DEMO-...` references when `ENABLE_DEMO_PAYMENTS=True`, keeping `Payment` and `Booking` status separate until backend verification advances `AWAITING_PAYMENT -> COMPLETED`.
  - Preserved `CUSTOMER_PHOTO`, `BEFORE_PHOTO`, and `AFTER_PHOTO` evidence visibly across `WORK_SUBMITTED`, `AWAITING_PAYMENT`, and `COMPLETED`.
- **Multi-Client Implementation Completed:**
  - **React Operations Portal (`admin_portal/`):** Role-separated `CUSTOMER_SUPPORT` (`/support`, `/support/bookings/:id`) and `ADMIN` (`/`, `/technicians`, `/bookings`, `/catalog`, `/users`, `/finance`, `/moderation`, `/settings`) workspaces with Support account provisioning, booking claim/takeover, clickable `tel:` / `wa.me/` links, WhatsApp/Phone communication log, eligible technician assignment, Price Estimate builder, and Weekly Monday Payout authorization.
  - **React Customer Web (`customer_web/`):** Reads `/config/` to display Managed service catalog + aggregate availability, service request modal, and My Bookings drawer with Price Estimate approval & Demo Checkout (`eSewa`/`Khalti`/`Bank Transfer`), while preserving Direct technician discovery for `DIRECT` mode.
  - **Flutter App (`mobile_app/`):** Customer, Technician, Support, and Admin interfaces with circular profile photo cropping, wrapped 8-chip search suggestions, notification bell unread badge + 4.5s toast tag, pull-to-refresh & nav-tap refresh, full-page `CreatePriceEstimateScreen` + `ReviewPriceEstimateScreen`, `OnlinePaymentScreen` with selectable demo channels, `TechnicianSchedulesScreen`, `TechnicianEarningsScreen`, `SupportDashboardScreen`, `SupportBookingDetailScreen`, and `AdminDashboardScreen`.
- **Documentation Sync:** Updated `README.md`, `PROJECT_OVERVIEW.md`, `REQUIREMENTS.md`, `ARCHITECTURE.md`, `DATABASE_DESIGN.md`, `API_DOCUMENTATION.md`, `SETUP_GUIDE.md`, `UI_UX_DESIGN_SYSTEM.md`, and `DEVELOPMENT_LOG.md`.
- **OpenAPI Cleanup & Demo Walkthrough Seeder:**
  - Resolved all 24 `drf-spectacular` schema generation errors and 7 warnings (`spectacular --validate --fail-on-warn` now exits `0` cleanly via `ENUM_NAME_OVERRIDES` + explicit `@extend_schema` annotations across `bookings`, `payments`, and `config/settings/base.py`).
  - Added idempotent `python manage.py seed_demo_data` command (`apps/admin_ops/management/commands/seed_demo_data.py`) populating demo `ADMIN`, `CUSTOMER_SUPPORT`, `CUSTOMER`, and `TECHNICIAN` accounts, Ghorahi addresses, Mon–Sun schedules, payout preferences, and 4 Managed bookings across `REQUESTED`, `AWAITING_CUSTOMER_APPROVAL`, `AWAITING_PAYMENT`, and `COMPLETED` (with 5% commission earning & Monday payout batch).

---

## Session 013 — 2026-12-19 | Support-Managed Booking Architecture, Separate Support Portal, Payment QR & Real Support Number

### Work Completed
- **Separate Portals & Real Support Number (`+9779810742182`):**
  - Separated standalone `support_portal/` (port `5175`, `CUSTOMER_SUPPORT` only) from `admin_portal/` (port `5173`, `ADMIN` only).
  - Updated official Support WhatsApp & Phone contact to `+9779810742182` (`+977 9810742182`) across backend defaults, live PostgreSQL `PlatformConfiguration`, `customer_web/`, `mobile_app/`, and tests.
  - Added `BookingSourceChannel.WEB` (`bookings.0006`) and 2-choice Managed service request flow (Option A: WhatsApp/Call vs Option B: Optional Booking Form) across `customer_web/` and `mobile_app/`.
- **Backend Audit Attribution, Support-Operated Lifecycle & Payment QR (`admin_ops.0004`, `bookings.0007`):**
  - Added `payment_instructions` & `payment_qr_image` to `PlatformConfiguration`, exposed as `payment_instructions` and `payment_qr_url` on `GET /api/v1/config/` and editable via multipart `PATCH /api/v1/admin/config/`.
  - Added `decision_maker`, `recorded_by`, `communication_channel`, and `decision_timestamp` to `BookingActivityLog`, and `provided_by` + `source_channel` to `BookingAttachment`.
  - Enabled `CUSTOMER_SUPPORT` / `ADMIN` to execute `start_work`, `complete_work` (`AFTER_PHOTO` evidence gate still enforced), attachment uploads, and dev-only `support_record_demo_payment` (`POST /api/v1/bookings/<id>/payment/record-demo/`, strictly gated by `ENABLE_DEMO_PAYMENTS=True`, `is_demo=True`, 5% commission earning creation).
  - Fixed `DemoPaymentProvider.verify()` call in `support_record_demo_payment` to include `stored_payload=payment.provider_payload` (caught by new E2E test).
- **Admin Portal (`admin_portal/`) & Support Portal (`support_portal/`):**
  - Added Payment Instructions textarea, QR image multipart upload & preview to `PlatformSettingsPage.tsx`.
  - Upgraded `SupportBookingDetailPage.tsx` with Customer/Before/After photo uploaders + channel attribution, Start Work / Complete Work buttons, Payment QR preview + WhatsApp sharing, dev-only Record Demo Payment button (via `ConfirmModal`), and `Decision Maker` / `Recorded By` / `Channel` badges on Activity Log entries.
- **View-Focused Customer & Technician Apps (`customer_web/`, `mobile_app/`):**
  - In `MANAGED` mode, `customer_web` `MyBookingsDrawer`, Flutter `BookingDetailScreen`, and Flutter `TechnicianBookingDetailScreen` display live read-only status, estimates, recorded decisions, uploaded photos, Payment Instructions/QR (customer), and prominent WhatsApp/Call Support actions — keeping `DIRECT` mode operational controls fully preserved behind `business_model == DIRECT`.
- **Verification:**
  - `admin_portal`: `npm run lint` (0 errors, 1 Fast-Refresh warning) & `npm run build` passed.
  - `support_portal`: `npm run lint` (0 warnings, 0 errors) & `npm run build` passed.
  - `customer_web`: `npm run build` passed.
  - Backend: 46/46 Django tests (including new `test_support_operated_full_managed_lifecycle_with_audit_attribution`) + `spectacular --validate --fail-on-warn`.
  - Flutter: `flutter analyze` (0 issues) + 39/39 widget tests (including new view-focused Managed Payment QR test).

---

## Session 014 — 2026-12-24 | Manual Payment Confirmation, Receipt Upload, Eligible Technician Visibility & Cleanup

### Changes Reviewed & Integrated
- **Manual Offline / QR Payment Confirmation (`payments.0005_payment_receipt_image`):**
  - Added `Payment.receipt_image` (`payments/receipts/`, max 5 MB) exposed as `receipt_url` on `PaymentSerializer` and `BookingSerializer.get_payment_summary` (masked to `None` for `TECHNICIAN`).
  - Added `POST /api/v1/bookings/<uuid:booking_id>/payment/confirm-manual/` (`SupportConfirmManualPaymentView`, `confirm_manual_payment`) — works regardless of `ENABLE_DEMO_PAYMENTS`, sets `is_demo=False`, supports idempotency keys, logs `decision_maker`/`recorded_by`/`channel`, creates 5% commission `TechnicianEarning`, marks booking `COMPLETED`, and notifies both Customer and Technician.
  - Added receipt preview links in `support_portal`, `customer_web`, and Flutter `BookingDetailScreen`, plus dynamic `(Demo)` suffix in `PaymentSummaryModel.methodLabel`.
- **Eligible Technicians Sorting (`find_eligible_technicians_for_service`):**
  - Enabled `include_unmatched=True` in `SupportEligibleTechniciansView` so Support sees all verified technicians ranked by eligibility, service match, category match, workload, and rating, with `reasons`, `services`, `is_available`, and `matches_service`.
- **Support Portal Endpoint Fixes:**
  - Fixed `startWork` / `completeWork` URLs in `support_portal/src/api/adminApi.ts` from `/start-work/` & `/complete-work/` to `/start/` & `/complete/`.
- **Targeted Code Cleanups:**
  - Removed the duplicate **Record Simulated Demo Payment** card and `recordDemoPayment` helper from `support_portal/` so Support has a single clean **Confirm Received Payment** workflow.
  - Restricted the Support Portal **Confirm Received Payment** form and Customer Web **Pay Now** button strictly to `status === 'AWAITING_PAYMENT'` (fixing a 400 `BOOKING_NOT_READY_FOR_PAYMENT` error that occurred if clicked on `CONFIRMED` bookings).
  - Updated `DATABASE_DESIGN.md`, `API_DOCUMENTATION.md`, and `DEVELOPMENT_LOG.md`.


