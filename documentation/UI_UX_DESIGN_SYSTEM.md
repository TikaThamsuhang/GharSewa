# GHARSEWA — UI/UX Design System & User Flows
*Document version: 2.0 | 2026-12-17 | Managed Services Release*

> **Design North Star:** Clean, trustworthy, low-friction interface designed for Nepalese households, local technicians, and operations coordinators in Ghorahi — clear terminology ("Price Estimate", not jargon), generous touch targets, `NPR` formatting, `+977` phone handling, circular profile photo cropping for users/technicians (with `BoxFit.cover` rectangular cards where needed), and explicit Demo Mode banners during development.

---

## 1. Colour Palette

| Token | Hex | Usage |
|---|---|---|
| `primary` | `#0D6E6E` | Primary actions, app bars, active navigation, trust highlights |
| `primaryDark` | `#094F4F` | Pressed states, gradient accents |
| `primarySoft` | `#E6F4F4` | Soft badges, selected chips, subtle icon containers |
| `accent` | `#E67E22` | Secondary highlights, star ratings, Price Estimate callout badges |
| `background` | `#F8FAFC` | Main scaffold background |
| `surface` | `#FFFFFF` | Cards, bottom sheets, form containers |
| `textPrimary` | `#0F172A` | Headings, primary copy |
| `textSecondary` | `#475569` | Subtitles, helper labels, metadata |
| `border` | `#E2E8F0` | Card outlines, input borders, dividers |
| `success` | `#15803D` | Verified badge, Confirmed, Completed, Paid |
| `warning` | `#D97706` | Received/Pending, On Hold, Demo Mode banner |
| `error` | `#DC2626` | Validation errors, Declined, Cancelled, Disputed |
| `info` | `#2563EB` | In Progress, Informational banners |

---

## 2. Customer-Facing Terminology Standard

To keep household flows intuitive across Nepal, customer & technician interfaces standardize on clear language while retaining backend identifiers safely:

| Domain Concept | Customer/Technician Label |
|---|---|
| `Quotation` / `Quote` | **Price Estimate** |
| `Submit Quotation` | **Send Price Estimate** (`Create Price Estimate` -> dedicated `Review Price Estimate` page) |
| `Quotation Amount` | **Estimated Amount** |
| `Quotation Rejected` | **Price Estimate Declined** |
| `Revised Quotation` | **Updated Price Estimate** |
| `Booking Type` (`workflow`) | **Booking Type** (`Quote Required` / `Inspection First`) |

---

## 3. Navigation & Role Presentation

- **Guest / Unauthenticated:** Browses services cleanly; in `MANAGED` mode shows aggregate availability (`Available`, `Limited`, `Unavailable`) with wrapped Quick Search chips (`max 8`, no horizontal overflow) and centrally aligned Guest Profile screen.
- **Customer (`CUSTOMER`):** 4-tab bar (`Home`, `Services`, `Bookings`, `Profile`) with pull-to-refresh + tab-tap refresh, notification bell badge + 4.5s toast popup, dedicated Price Estimate breakdown viewer, Before/After job photo gallery viewer (persisting across `WORK_SUBMITTED`, `AWAITING_PAYMENT`, and `COMPLETED`), and Online Demo Checkout (`eSewa`, `Khalti`, `Bank Transfer`, `Demo Payment` simulation).
- **Technician (`TECHNICIAN`):** 4-tab bar (`Dashboard`, `Requests`, `Services`, `Profile`) with dedicated Mon–Sun Working Schedule & Leave management, full-page `Create Price Estimate` -> `Review Price Estimate` confirmation flow, Before/After work evidence uploader, and 95% Net Earnings + Monday Weekly Payouts ledger.
- **Customer Support (`CUSTOMER_SUPPORT`):** Primary operational experience in `admin_portal/` (`/support` & `/support/bookings/:id`) and Flutter `/support` mobile queue — Claim/Takeover ownership controls, clickable `tel:` / `wa.me/` links, WhatsApp/Phone communication logger, eligible technician matcher, Price Estimate builder & offline approval controls.
- **Administrator (`ADMIN`):** `admin_portal/` Executive Overview, Technician Verification (with private ID modal), Service Catalog, Users & Support Provisioning, Weekly Monday Payout authorization, Platform Settings, Complaints, and Audit Logs.

---

## 4. Managed Mode Visual Flow

```mermaid
flowchart LR
    A[Customer Requests Service / Pin Map / Photos] --> B[Confirmation: Received by GHARSEWA Support]
    B --> C[Support Claims & Assigns Verified Technician]
    C --> D[Support Coordinates via WhatsApp/Phone & Logs Record]
    D --> E[Itemized Price Estimate / Inspection Approved]
    E --> F[Technician Completes Work + Before/After Photos]
    F --> G[Customer Reviews Photos & Pays Online via GHARSEWA]
    G --> H[Backend Verifies Payment -> Booking COMPLETED + 95% Net Tech Earning]
```
