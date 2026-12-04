# GHARSEWA — MVP Requirements
*Document version: 1.0 | 2026-11-27 | Phase 1: Open Service Marketplace*

> [!NOTE]
> Features are classified using the **MoSCoW** method:
> - **M** = Must Have (launch blocker)
> - **S** = Should Have (high value, not a blocker)
> - **C** = Could Have (nice to have)
> - **F** = Future Release (Phase 2+)

---

## 1. Authentication & Accounts

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| A1 | Register with Nepalese phone number + password | M | Phone required (`+977...`), primary identifier |
| A2 | Optional email address on account | S | Unique when provided, nullable |
| A3 | Phone OTP verification (`phone_verified`) | M | Required for account activation (console OTP in dev, SMS in prod) |
| A4 | Log in with phone number + password | M | |
| A5 | JWT access + refresh token auth | M | Stateless, mobile-friendly |
| A6 | Log out (token invalidation) | M | |
| A7 | Change password | M | |
| A8 | Forgot password / reset via OTP | S | Phone OTP |
| A9 | Select role at registration (Customer / Technician) | M | |
| A10 | Profile picture upload | S | |
| A11 | Delete account (privacy) | S | GDPR-style |
| A12 | Social login (Google) | F | Phase 2 |
| A13 | Multi-role support (one user, multiple roles) | F | Phase 3 |

---

## 2. Customer Features

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| C1 | View and edit customer profile | M | Name, phone, email, photo |
| C2 | Add and manage multiple service addresses | M | Label, street, city, GPS coords |
| C3 | Browse service categories | M | Admin-managed categories |
| C4 | Search services by keyword | S | |
| C5 | Filter technicians by category, rating, area | S | |
| C6 | View technician public profile | M | Skills, experience, rating, verification badge |
| C7 | Submit a booking request | M | Category, description, address, preferred time |
| C8 | Attach photos to booking request | S | Problem photos |
| C9 | View incoming quotation from technician | M | |
| C10 | Approve or reject quotation | M | |
| C11 | View real-time booking status | M | Status history timeline |
| C12 | Confirm job completion | M | |
| C13 | Submit rating and review | M | 1–5 stars + text |
| C14 | Submit complaint about a job | S | |
| C15 | View full booking history | M | |
| C16 | Receive push notifications | M | Booking updates, quotes |
| C17 | In-app messaging with technician | F | Phase 2 |
| C18 | Favourite / save technicians | C | |
| C19 | View technician's work photos | S | Before/after photos |

---

## 3. Technician / Service Provider Features

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| T1 | Register as technician | M | |
| T2 | Complete professional profile | M | Bio, skills, experience, photo |
| T3 | Submit identity verification document | M | NID/citizenship photo |
| T4 | Select service categories | M | Multiple allowed |
| T5 | Set service area (city/district level) | M | |
| T6 | Set availability (available / unavailable) | S | Simple toggle |
| T7 | Receive new booking request notifications | M | Push notification |
| T8 | View incoming booking requests | M | |
| T9 | Accept or reject a booking request | M | With optional reason |
| T10 | Submit a quotation | M | Price, description, estimated time |
| T11 | Revise quotation (if rejected by customer) | S | |
| T12 | Update booking/job status | M | In Progress → Completed etc. |
| T13 | Upload job photos (before/after) | S | |
| T14 | View job and booking history | M | |
| T15 | View ratings and reviews received | M | |
| T16 | View earnings summary | S | Record of completed job values |
| T17 | Manage service listings | S | Add/update what they offer |
| T18 | Withdraw availability from platform | M | Soft deactivation |

---

## 4. Administrator Features

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| AD1 | Manage all user accounts (view, search, suspend) | M | Via Django Admin |
| AD2 | Review technician registration submissions | M | |
| AD3 | Approve or reject technician verification | M | With reason |
| AD4 | Manage service categories (create, edit, deactivate) | M | No code change needed |
| AD5 | Manage service listings | M | |
| AD6 | Monitor all bookings | M | Filter by status, date, technician |
| AD7 | View quotation activity | S | |
| AD8 | Handle customer complaints | M | Assign, resolve, close |
| AD9 | Suspend or reactivate accounts | M | |
| AD10 | View platform statistics dashboard | S | Counts: bookings, users, revenue |
| AD11 | Manage payment records | S | Manual payment confirmation |
| AD12 | Audit log of admin actions | S | |
| AD13 | Custom admin dashboard (React) | F | Phase 2 |

---

## 5. Booking Workflow

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| B1 | Customer submits booking request | M | |
| B2 | Technician receives and can accept/reject | M | |
| B3 | Technician submits quotation after acceptance | M | |
| B4 | Customer approves/rejects quotation | M | |
| B5 | Booking becomes confirmed after approval | M | |
| B6 | Technician marks job In Progress | M | |
| B7 | Technician marks job Completed | M | |
| B8 | Customer confirms completion | M | |
| B9 | Customer submits review | M | |
| B10 | Booking cancellation (by either party, with reason) | M | |
| B11 | Dispute / escalation to admin | S | |
| B12 | Booking status history timeline | M | Every transition recorded |
| B13 | Valid state transition enforcement (backend) | M | |

### Booking Types & States

**Booking Types:** `QUOTE_REQUIRED`, `INSPECTION_FIRST`

```
QUOTE_REQUIRED:
REQUESTED → ACCEPTED → QUOTATION_SENT → CONFIRMED → IN_PROGRESS → COMPLETED
                             ↓
                    QUOTATION_REJECTED → QUOTATION_SENT (revised)

INSPECTION_FIRST:
REQUESTED → ACCEPTED → INSPECTION_SCHEDULED → INSPECTION_COMPLETED → QUOTATION_SENT → CONFIRMED → IN_PROGRESS → COMPLETED
                                                                   └─→ CONFIRMED (customer approves direct price agreement)

Early termination / Escalation:
REQUESTED → REJECTED (by technician)
REQUESTED / ACCEPTED / INSPECTION_SCHEDULED / INSPECTION_COMPLETED / QUOTATION_SENT / QUOTATION_REJECTED / CONFIRMED → CANCELLED
IN_PROGRESS → DISPUTED → COMPLETED / CANCELLED (by admin with recorded reason)
```

---

## 6. Quotation Workflow

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| Q1 | Technician submits quotation with cost breakdown (`labour_cost`, `material_cost`, `additional_cost`, `total_amount`), description, and `valid_until` | M | |
| Q2 | Customer reviews quotation cost breakdown | M | |
| Q3 | Customer approves or rejects (records `customer_response_at`) | M | Rejects expired quotes |
| Q4 | On rejection, technician submits revised `version` | M | Previous versions preserved |
| Q5 | Quotation history stored (all versions immutable) | M | |
| Q6 | Multi-technician quotation comparison | F | Phase 2 |

---

## 7. Technician Verification

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| V1 | Technician submits NID or citizenship scan | M | Stored in private non-public storage; admin-only access |
| V2 | Admin reviews and approves/rejects/suspends | M | Status: `PENDING_VERIFICATION`, `VERIFIED`, `REJECTED`, `SUSPENDED` |
| V3 | Admin approval required before public visibility or bookings | M | Only `VERIFIED` technicians appear in search/receive bookings |
| V4 | Verification badge shown on verified technician profiles | M | |
| V5 | Rejected technicians can resubmit corrected documents | M | Resets to `PENDING_VERIFICATION` and logs audit entry |
| V6 | Verification decisions logged in audit history | M | Actor, action, previous/new status, timestamp, reason |
| V7 | Background check integration | F | Phase 3 |

---

## 8. Reviews & Ratings

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| R1 | Customer reviews technician after job completion | M | 1–5 stars + text |
| R2 | Technician's average rating displayed on profile | M | |
| R3 | Reviews visible on technician public profile | M | |
| R4 | Admin can remove inappropriate reviews | S | |
| R5 | Technician reviews customer | F | Phase 2 |

---

## 9. Complaints

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| CP1 | Customer submits complaint about a completed job | S | |
| CP2 | Admin views and manages complaints | M | |
| CP3 | Complaint status tracking | S | Open, In Review, Resolved, Closed |
| CP4 | Complaint resolution notification to customer | S | |

---

## 10. Notifications

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| N1 | Push notification via Firebase Cloud Messaging | M | |
| N2 | Notify customer: booking accepted | M | |
| N3 | Notify customer: quotation received | M | |
| N4 | Notify customer: job completed by technician | M | |
| N5 | Notify technician: new booking request | M | |
| N6 | Notify technician: quotation approved/rejected | M | |
| N7 | In-app notification centre | S | |
| N8 | Email notifications | S | |
| N9 | SMS notifications | F | Phase 2 |

---

## 11. Service Categories & Listings

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| SC1 | Pre-loaded initial categories (9 types) | M | Admin can manage |
| SC2 | Admin can add/edit/deactivate categories | M | |
| SC3 | Category icons and descriptions | S | |
| SC4 | Technician lists services under categories | M | |
| SC5 | Service listing includes description and indicative price range | S | |

---

## 12. Location Handling

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| L1 | Customer stores addresses with lat/lng | M | |
| L2 | Technician sets service area (district/city level) | M | |
| L3 | Filter technicians by location | S | |
| L4 | Map view of technicians | F | Phase 2 |
| L5 | PostGIS for advanced geo queries | F | Phase 2 |

---

## 13. Payments

| # | Feature | Priority | Notes |
|---|---------|----------|-------|
| P1 | Cash payment recording | M | Admin manually confirms |
| P2 | Payment status per booking | M | Unpaid, Paid, Disputed |
| P3 | eSewa integration | F | Phase 2 |
| P4 | Khalti integration | F | Phase 2 |
| P5 | Commission calculation | F | Phase 2 |

---

## Explicitly Out of Scope (Phase 1)

- Construction project management
- BOQ preparation
- Supplier marketplace
- In-app messaging/chat
- Social login
- Multi-role user accounts
- Multi-technician quote comparison
- SMS OTP (may use email OTP instead)
- Custom React admin dashboard
- Live payment integration
- PostGIS / map view
