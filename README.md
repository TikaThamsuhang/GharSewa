# GHARSEWA — Managed Home Services Platform

GHARSEWA is a digital home-services platform starting in **Ghorahi, Dang, Nepal** (`NPR`).

The platform operates under a **backend-controlled Managed Services model** (`ACTIVE_BUSINESS_MODEL = MANAGED`) for initial launch while preserving the full **Direct Marketplace (`DIRECT`)** workflow for future activation (`HYBRID` reserved).

## Operating Model Overview (`MANAGED` Default)

1. **Customers** browse services and submit optional service requests via the **Flutter Mobile App** or **Customer Web (`customer_web/`)**, or reach **GHARSEWA Support** directly on WhatsApp / Phone (`+977 9810742182`). In `MANAGED` mode, customer booking screens are **view-focused** (live status, Price Estimates, recorded decisions, uploaded photos, Payment Instructions & QR code, receipts, and Support contact).
2. **GHARSEWA Customer Support (`CUSTOMER_SUPPORT`)** operates the dedicated **Support Portal (`support_portal/`, port `5175`)** as the central booking operator — creating/editing requests, uploading Customer/Before/After photos with source attribution, coordinating with customers and technicians via WhatsApp/Phone, assigning technicians, entering/sending Price Estimates, recording approvals, starting/completing work, reviewing submissions, sharing Payment QR/instructions, and recording dev Demo Payments (`decision_maker` vs `recorded_by` audited).
3. **Technicians (`TECHNICIAN`)** maintain their profile, offered services, Ghorahi/Dang service areas, weekly Mon–Sun schedules, leave blocks, and payout preferences. In `MANAGED` mode, assigned job screens are **view-focused** (authorized location, scope, approved estimates, photos, and earnings/payout history); technicians coordinate acceptance, estimates, and work evidence through GHARSEWA Support and receive **weekly Monday payouts** after GHARSEWA's **5% platform commission** deduction.
4. **Administrators (`ADMIN`)** operate the separate **Admin Portal (`admin_portal/`, port `5173`)** to verify technicians, manage service categories & platform configuration (`MANAGED` / `DIRECT` / `HYBRID`, commission %, support phone/WhatsApp, **payment instructions & QR image**), provision Support accounts, review financial summaries, authorize weekly Monday payouts, and resolve escalated disputes/refunds.

## Tech Stack

| Layer | Technology | Location |
|---|---|---|
| Backend API | Django 5 + Django REST Framework + SimpleJWT + PostgreSQL 17 | `backend/` |
| Mobile App | Flutter 3 + Riverpod + GoRouter + Dio (Customer, Technician, Support, Admin) | `mobile_app/` |
| Operations Portal | React 19 + TypeScript + Vite + Tailwind CSS + TanStack Query (`ADMIN` only) | `admin_portal/` |
| Support Portal | React 19 + TypeScript + Vite + Tailwind CSS + TanStack Query (`CUSTOMER_SUPPORT` & `ADMIN`) | `support_portal/` |
| Customer Web | React 19 + TypeScript + Vite + Tailwind CSS + TanStack Query | `customer_web/` |
| Documentation | Architecture, Schema, API, Requirements, Setup, UI/UX, Dev Log | `documentation/` |

## Project Structure

```
GharSewa/
├── backend/              # Django REST API + PostgreSQL models & tests
├── mobile_app/           # Flutter mobile app (Customer, Technician, Support, Admin)
├── admin_portal/         # React Admin Portal (ADMIN only, port 5173)
├── support_portal/       # React Customer Support Portal (CUSTOMER_SUPPORT, port 5175)
├── customer_web/         # React Customer Web App (Managed request + Direct preserved, port 5174)
└── documentation/        # System design, API, schema, setup, and dev logs
```

## Documentation Index

| Document | Contents |
|---|---|
| [Project Overview](documentation/PROJECT_OVERVIEW.md) | Vision, Managed Services operating model, user roles, Implemented vs Planned scope |
| [Requirements](documentation/REQUIREMENTS.md) | Functional requirements for Customer, Technician, Support, Admin, Payments & Payouts |
| [Architecture](documentation/ARCHITECTURE.md) | Multi-client system diagram, RBAC, Support ownership lock, Managed & Direct state machines |
| [Database Design](documentation/DATABASE_DESIGN.md) | PostgreSQL ERD, tables, constraints, financial decimal rules, payout & audit schema |
| [API Documentation](documentation/API_DOCUMENTATION.md) | All `/api/v1/` endpoints across auth, config, services, bookings, estimates, payments & payouts |
| [Setup Guide](documentation/SETUP_GUIDE.md) | Local development setup for Backend, Flutter, Admin/Support Portal, and Customer Web |
| [UI/UX Design System](documentation/UI_UX_DESIGN_SYSTEM.md) | Design tokens, role navigation, Price Estimate UX, and Demo Payment presentation |
| [Development Log](documentation/DEVELOPMENT_LOG.md) | Chronological session log of implemented features and verified test runs |

## Quick Local Run Commands

```powershell
# 1. Backend API (http://127.0.0.1:8000)
cd backend
.\.venv\Scripts\python.exe manage.py migrate
.\.venv\Scripts\python.exe manage.py runserver

# 2. Admin Portal (http://127.0.0.1:5173 — ADMIN only)
cd admin_portal
npm run dev -- --port 5173

# 3. Customer Support Portal (http://127.0.0.1:5175 — CUSTOMER_SUPPORT)
cd support_portal
npm run dev -- --port 5175

# 4. Customer Web App (http://127.0.0.1:5174)
cd customer_web
npm run dev -- --port 5174

# 5. Flutter Mobile App
cd mobile_app
flutter run
```
