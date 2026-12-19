# GHARSEWA — Project Overview
*Document version: 2.0 | 2026-12-17 | Managed Services Launch Release*

---

## Vision

GHARSEWA is a digital home-services platform connecting households in Nepal with verified local technicians — plumbers, electricians, AC technicians, appliance repair specialists, carpenters, painters, cleaners, and solar installers — **starting in Ghorahi, Dang**.

GHARSEWA removes friction for both households and skilled workers: households submit simple service requests without vetting technicians themselves, and technicians focus strictly on assigned technical work without managing customer enquiries or price negotiations.

---

## Operating Model (`ACTIVE_BUSINESS_MODEL = MANAGED`)

The platform supports three backend-controlled operating modes (`PlatformConfiguration.active_business_model`):

| Mode | Status | Behaviour |
|---|---|---|
| `MANAGED` | **Active (Launch)** | Customers browse services and aggregate availability (`AVAILABLE`, `LIMITED`, `UNAVAILABLE`), never individual technicians. `CUSTOMER_SUPPORT` coordinates every booking via WhatsApp/Phone + GHARSEWA portal, assigns verified technicians, relays Price Estimates, and tracks completion. |
| `DIRECT` | **Preserved (Inactive)** | Customers can browse verified technician profiles, select a technician directly, receive direct quotations, and manage peer-to-peer booking transitions. Preserved in backend, Flutter, and Web for future activation without data migration. |
| `HYBRID` | **Reserved** | Reserved enum option for future selective Managed + Direct routing. |

---

## Launch Service Categories

Initial categories seeded in PostgreSQL (`python manage.py seed_categories`):

1. **Plumbing** — Pipe repair, tap installation, tank cleaning, bathroom fitting
2. **Electrical** — Wiring, switchboard repair, MCB/fuse, inverter/backup setup
3. **AC & Cooling** — AC servicing, gas refilling, installation, uninstallation
4. **Appliance Repair** — Washing machine, refrigerator, microwave, geyser repair
5. **Carpentry** — Door/window repair, furniture assembly, lock fitting
6. **Painting & Masonry** — Interior/exterior painting, dampness/leakage repair
7. **Cleaning & Sanitisation** — Home deep cleaning, water tank sanitisation, sofa cleaning
8. **Solar & Water Pump** — Solar water heater servicing, rooftop solar maintenance, motor pump repair
9. **General Handyman** — TV mounting, curtain rods, minor household fixes

---

## Target Users & Roles

| Role | Identifier | Key Responsibilities |
|---|---|---|
| **Customer** | `CUSTOMER` | Browse services, choose WhatsApp/Call Support (`+977 9810742182`) or optional request form; view live booking status, Price Estimates, recorded decisions, uploaded photos, Payment Instructions & QR code, receipts, and history. Booking views are **view-focused** in `MANAGED` mode (no mandatory in-app approvals/uploads). Never exposed to technician identity/schedules in `MANAGED` mode. |
| **Technician** | `TECHNICIAN` | Upload citizenship/NID for Admin verification; configure offered services, Ghorahi/Dang service areas, weekly Mon–Sun schedules, leave blocks & payout preferences. Assigned jobs are **view-focused** in `MANAGED` mode (view instructions, authorized location, approved estimates, photos, and 95% net earnings/payouts; coordinate job actions with Support via WhatsApp/Phone). |
| **Customer Support** | `CUSTOMER_SUPPORT` | Central operational operator in the standalone **Support Portal (`support_portal/`)**. Claims/manages customer bookings (`409` concurrent ownership protection), creates/edits Phone/WhatsApp bookings, uploads Customer/Before/After photos with source attribution, logs WhatsApp/Phone communications, assigns/replaces eligible verified technicians, records technician Accept/Decline, submits/sends itemized Price Estimates, records customer approvals/rejections, starts/completes work, reviews submissions, shares Payment Instructions & QR codes, records dev Demo Payments, logs complaints, and escalates serious disputes to Admin. Cannot verify/suspend technicians, change platform config, set commission, or authorize payouts. |
| **Administrator** | `ADMIN` | Platform authority in the separate **Admin Portal (`admin_portal/`)**. Verifies/rejects/suspends technicians (viewing private ID docs), provisions `CUSTOMER_SUPPORT` accounts, manages service catalog & `PlatformConfiguration` (`MANAGED`/`DIRECT`/`HYBRID`, commission % & basis, Support contacts, Payment Instructions & QR image), authorizes/marks weekly Monday payouts as `PAID`/`FAILED`, processes refunds, moderates reviews, resolves disputes, and inspects immutable audit logs. |

---

## Financial Model

- **Customer Online Payments:** Customers pay online before a completed job finalizes to `COMPLETED`.
- **Development Demo Checkout:** Controlled by `ENABLE_DEMO_PAYMENTS` on the backend (`DemoPaymentProvider`). Offers selectable simulated `eSewa`, `Khalti`, `Bank Transfer`, and `Demo Payment` channels strictly in dev, recording `is_demo=True` and HMAC-signed `DEMO-...` references. Blocked (`503`/`403`) in production.
- **Platform Commission:** Configurable via `PlatformConfiguration.commission_rate_percent` (default **5.00%**) and `commission_basis` (`FULL_AMOUNT` default vs `LABOUR_ONLY` configurable by Admin).
- **Weekly Technician Payouts:** Calculated Mon–Sun weekly per verified technician (`95%` net of eligible amount) and settled every Monday via Admin-authorized `WeeklyPayout` batches to the technician's preferred Bank Account, eSewa, or Khalti payout method.

---

## Implementation Status (Implemented vs Planned for Future)

| Area | Status | Notes |
|---|---|---|
| Core Django REST API, RBAC, Support Coordination, Price Estimates, Reviews, Complaints | **Implemented** | Covered by automated Django test suite |
| Backend Demo Payment Provider (`DEMO`, `ESEWA`, `KHALTI`, `BANK_TRANSFER` simulation), Earnings & Weekly Payouts | **Implemented (Dev Demo Mode)** | Production live eSewa/Khalti merchant gateway integration is **Planned for Future** |
| React Admin Portal (`admin_portal/`, `ADMIN` only, port `5173`) | **Implemented** | Technician verification, catalog, users, Support provisioning, financial payouts, Payment QR & platform settings |
| React Support Portal (`support_portal/`, `CUSTOMER_SUPPORT`, port `5175`) | **Implemented** | Standalone centralized booking workspace with full Support-operated lifecycle, photo uploads, QR sharing & audit logs |
| React Customer Web (`customer_web/`, port `5174`) | **Implemented** | Managed 2-choice service flow (WhatsApp/Call vs optional `WEB` form), view-focused My Bookings with Payment QR + Direct fallback |
| Flutter Mobile App (`mobile_app/`) | **Implemented** | Customer, Technician, Support & Admin roles with GoRouter & Riverpod |
| Push Notifications (Firebase FCM) | **Partially Implemented** | DB notifications, unread counts & `/auth/device-token/` implemented; live FCM push requires `FIREBASE_CREDENTIALS_PATH` credentials (**Planned for Production**) |
| Live WhatsApp Business API / In-App Chat | **Planned for Future** | Deliberately uses direct `tel:` / `wa.me/` links + structured GHARSEWA audit logging in Phase 1 |
| Nepali Language Localization & Multi-City Expansion | **Planned for Future** | English launch in Ghorahi, Dang |
