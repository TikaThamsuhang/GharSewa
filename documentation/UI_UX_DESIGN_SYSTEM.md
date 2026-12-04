# GHARSEWA — UI/UX Design System & User Flows
*Document version: 1.0 | 2026-12-04 | Phase 1 Mobile App*

> **Design North Star:** Clean, trustworthy, low-friction interface designed for Nepalese households and local technicians in Ghorahi — clear labels, generous touch targets, `NPR` formatting, `+977` phone handling, and resilient loading/empty/error/offline states.

---

## 1. Colour Palette

| Token | Hex | Usage |
|-------|-----|-------|
| `primary` | `#0D6E6E` | Primary actions, app bars, active navigation, trust highlights |
| `primaryDark` | `#094F4F` | Pressed states, gradient accents |
| `primarySoft` | `#E6F4F4` | Soft badges, selected chips, subtle icon containers |
| `accent` | `#E67E22` | Secondary highlights, star ratings, callout badges |
| `accentSoft` | `#FDF2E9` | Pending quotation / inspection badges |
| `background` | `#F8FAFC` | Main scaffold background |
| `surface` | `#FFFFFF` | Cards, bottom sheets, form containers |
| `textPrimary` | `#0F172A` | Headings, primary copy |
| `textSecondary` | `#475569` | Subtitles, helper labels, metadata |
| `border` | `#E2E8F0` | Card outlines, input borders, dividers |
| `success` | `#15803D` | Verified badge, Confirmed, Completed, Paid |
| `warning` | `#D97706` | Pending Verification, Quotation Sent, Inspection Scheduled |
| `error` | `#DC2626` | Validation errors, Rejected, Cancelled, Disputed |
| `info` | `#2563EB` | In Progress, Informational banners |

---

## 2. Typography

Uses clean system sans-serif (`Roboto` on Android, `SF Pro` on iOS) with Material 3 scale:

| Role | Size / Weight | Usage |
|------|---------------|-------|
| `headlineLarge` | `26sp` / Bold | Auth headers, greeting titles |
| `headlineSmall` | `20sp` / SemiBold | Screen titles, section headers |
| `titleMedium` | `16sp` / SemiBold | Card titles, technician names, booking titles |
| `bodyLarge` | `15sp` / Regular | Descriptions, quotation notes |
| `bodyMedium` | `14sp` / Regular | Form inputs, secondary copy |
| `labelLarge` | `15sp` / SemiBold | Primary & secondary button labels |
| `bodySmall` | `12sp` / Medium | Status chips, timestamps, helper text |

- Monetary values always render as **`NPR 1,200.00`** (or `NPR 1,200`).
- Phone numbers display in Nepalese format (`+977 98XXXXXXXX`).

---

## 3. Spacing System (4dp Grid)

| Token | Value | Usage |
|-------|-------|-------|
| `xs` | `4dp` | Tight icon-to-label gaps |
| `sm` | `8dp` | Related elements inside cards |
| `md` | `12dp` | Form field vertical spacing, chip gaps |
| `lg` | `16dp` | Standard screen padding & card internal padding |
| `xl` | `24dp` | Section separation |
| `xxl` | `32dp` | Auth screen top/bottom breathing room |

- Border radius: `12dp` for inputs/buttons, `16dp` for cards/dialogs, `999dp` for status pills.

---

## 4. Core Component Styles

- **Primary Button:** Full-width `48dp` height, `#0D6E6E` fill, white SemiBold label, `12dp` radius, inline spinner when loading.
- **Secondary / Outlined Button:** `48dp` height, `1dp` `#0D6E6E` border, `#0D6E6E` label (used for Reject, Cancel, Secondary actions).
- **Danger Button:** `#DC2626` outlined or filled for destructive confirmation (Cancel booking, Reject quote).
- **Form Inputs:** `16dp` horizontal padding, white fill, `1dp` `#E2E8F0` border (`2dp` `#0D6E6E` on focus, `#DC2626` on error), explicit label above or floating label, Nepalese `+977` prefix indicator on phone fields.
- **Cards:** White `#FFFFFF` surface, `0` elevation with `1dp` `#E2E8F0` border (`16dp` radius) for clean scannability even on lower-end Android screens.
- **Navigation Pattern:**
  - **Unauthenticated:** Stack flow (`/login` ↔ `/register` → `/verify-phone`)
  - **Customer Shell:** 4-tab `NavigationBar` (`Home`, `Services`, `Bookings`, `Profile`)
  - **Technician Shell:** 4-tab `NavigationBar` (`Dashboard`, `Requests`, `Services`, `Profile`)

---

## 5. Common Reusable Widgets (`lib/shared/widgets/`)

| Widget | Purpose |
|--------|---------|
| `GharSewaButton` | Primary/outlined/danger button with built-in loading spinner |
| `GharSewaTextField` | Consistent form input with Nepal phone helper & password visibility toggle |
| `AppStatusBadge` | Colour-coded pill for Booking, Quotation, and Technician verification statuses |
| `AsyncStateView` | Unified loading, empty, error, and offline retry states |
| `SectionHeader` | Clean title + optional "See all" action |
| `VerifiedBadge` | Trust shield badge shown next to `VERIFIED` technicians |

---

## 6. Main User Flows

### Customer Flow
```mermaid
flowchart LR
    A[Register / Login + OTP] --> B[Home: Categories & Verified Techs]
    B --> C[View Verified Technician Profile]
    C --> D[Request Booking: QUOTE_REQUIRED or INSPECTION_FIRST]
    D --> E[Track Status & Activity Log]
    E --> F{Pricing Step}
    F -->|Quote| G[Review Itemized Quotation -> Approve / Reject]
    F -->|Inspection| H[Inspection Done -> Approve Direct Price or Quote]
    G --> I[Confirmed -> Work In Progress -> Confirm Completion]
    H --> I
    I --> J[Rate & Review Technician]
```

### Technician Flow
```mermaid
flowchart LR
    A[Register / Login + OTP] --> B[Upload Citizenship / NID & Set Services/Areas]
    B --> C{Admin Verification}
    C -->|REJECTED| B
    C -->|VERIFIED| D[Receive Booking Requests]
    D --> E[Accept / Reject]
    E -->|QUOTE_REQUIRED| F[Submit Itemized Quotation]
    E -->|INSPECTION_FIRST| G[Schedule & Complete Inspection -> Quote or Direct Price]
    F --> H[Customer Approves -> Confirmed]
    G --> H
    H --> I[Start Work -> Upload Photos -> Mark Completed]
```
