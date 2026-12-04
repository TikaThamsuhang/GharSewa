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

