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
| **Customer** | `CUSTOMER` | Submit service requests with problem description, photos & map pin; approve/decline Price Estimates; pay online through GHARSEWA; confirm completion; rate service & submit complaints. Never exposed to technician identity/schedules in `MANAGED` mode. |
| **Technician** | `TECHNICIAN` | Upload citizenship/NID for Admin verification; configure offered services, Ghorahi/Dang service areas, weekly Mon–Sun schedules & leave blocks; accept/decline assigned jobs; upload Before/After photos & submit work; view 95% net earnings and weekly Monday payout batches. |
| **Customer Support** | `CUSTOMER_SUPPORT` | Central operational coordinator. Claims/manages customer bookings (`409` concurrent ownership protection), creates Phone/WhatsApp bookings on customers' behalf, logs WhatsApp/Phone communications, assigns/replaces eligible verified technicians, submits/sends itemized Price Estimates, records offline approvals, schedules inspections/appointments, holds/resumes bookings, logs customer complaints, and escalates serious disputes to Admin. Cannot verify/suspend technicians, change platform config, set commission, or authorize payouts. |
| **Administrator** | `ADMIN` | Platform authority. Verifies/rejects/suspends technicians (viewing private ID docs), provisions `CUSTOMER_SUPPORT` accounts, manages service catalog & `PlatformConfiguration` (`MANAGED`/`DIRECT`/`HYBRID`, commission % & basis), authorizes/marks weekly Monday payouts as `PAID`/`FAILED`, processes refunds, moderates reviews, resolves disputes, and inspects immutable audit logs. |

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
| React Operations Portal (`admin_portal/` for `ADMIN` & `CUSTOMER_SUPPORT`) | **Implemented** | Role-separated workspaces, Support Queue, Booking Workspace, Financial Payouts, Settings |
| React Customer Web (`customer_web/`) | **Implemented** | Managed service discovery & aggregate availability + request/estimate/demo-pay drawer + Direct fallback |
| Flutter Mobile App (`mobile_app/`) | **Implemented** | Customer, Technician, Support & Admin roles with GoRouter & Riverpod |
| Push Notifications (Firebase FCM) | **Partially Implemented** | DB notifications, unread counts & `/auth/device-token/` implemented; live FCM push requires `FIREBASE_CREDENTIALS_PATH` credentials (**Planned for Production**) |
| Live WhatsApp Business API / In-App Chat | **Planned for Future** | Deliberately uses direct `tel:` / `wa.me/` links + structured GHARSEWA audit logging in Phase 1 |
| Nepali Language Localization & Multi-City Expansion | **Planned for Future** | English launch in Ghorahi, Dang |
