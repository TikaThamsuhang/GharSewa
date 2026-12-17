# GHARSEWA — Setup Guide
*Document version: 2.0 | 2026-12-17*

---

## Prerequisites

| Tool | Required Version | Purpose |
|------|------------------|---------|
| Python | 3.11+ | Backend Django REST API (`backend/.venv`) |
| PostgreSQL | 16+ (17.4 tested) | Primary relational database |
| Node.js | 20+ | React portals (`admin_portal/` and `customer_web/`) |
| Flutter SDK | 3.19+ | Cross-platform mobile app (`mobile_app/`) |
| Git | Any | Version control |

---

## 1. Backend Setup (`backend/`)

### 1.1 Create & activate virtual environment

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\activate
pip install -r requirements/development.txt
```

### 1.2 Environment configuration (`.env`)

Copy `.env.example` to `.env`:

```powershell
copy .env.example .env
```

Key environment variables:
- `SECRET_KEY`, `DEBUG=True`, `ALLOWED_HOSTS=localhost,127.0.0.1,10.0.2.2`
- `DB_NAME=gharsewa`, `DB_USER=gharsewa_user`, `DB_PASSWORD=...`, `DB_HOST=localhost`, `DB_PORT=5432`
- `JWT_ACCESS_TOKEN_LIFETIME_MINUTES=60`, `JWT_REFRESH_TOKEN_LIFETIME_DAYS=14`
- `ENABLE_DEMO_PAYMENTS=True` (development only — enables `DemoPaymentProvider` simulation channels; must be `False` in production)
- `FIREBASE_CREDENTIALS_PATH=` (leave empty unless testing live Firebase push notifications)

### 1.3 Initialize database, seed data & test accounts

```powershell
cd backend
.\.venv\Scripts\python.exe manage.py migrate
.\.venv\Scripts\python.exe manage.py seed_categories
.\.venv\Scripts\python.exe manage.py createsuperuser
```

Ensure `PlatformConfiguration` exists with `active_business_model = "MANAGED"` (automatically provisioned with defaults on first `/api/v1/config/` call or editable in `Admin Portal → Settings` or Django Admin `/admin/`).

### 1.4 Run backend server & automated tests

```powershell
# Development server (http://127.0.0.1:8000)
.\.venv\Scripts\python.exe manage.py runserver

# Full Django test suite
.\.venv\Scripts\python.exe manage.py test

# Weekly Monday Payout batch command (cron / manual)
.\.venv\Scripts\python.exe manage.py generate_weekly_payouts
```

API root: `http://127.0.0.1:8000/api/v1/`
Swagger Docs: `http://127.0.0.1:8000/api/v1/docs/`
Django Admin: `http://127.0.0.1:8000/admin/`

---

## 2. Admin & Customer Support Portal (`admin_portal/`)

Both `ADMIN` and `CUSTOMER_SUPPORT` users sign into the same portal and are routed strictly to their role-permitted screens (`/support` for Customer Support; `/` Executive Overview + all oversight modules for Admin).

```powershell
cd admin_portal
npm install
# Optional: set VITE_API_BASE_URL in .env (defaults to http://127.0.0.1:8000/api/v1)
npm run dev -- --port 5173
```

Open `http://localhost:5173` and sign in with an `ADMIN` or `CUSTOMER_SUPPORT` phone number & password.

Build & lint verification:

```powershell
cd admin_portal
npm run lint
npm run build
```

---

## 3. Customer Web App (`customer_web/`)

Provides the browser storefront for Customers. Respects `/api/v1/config/` (`MANAGED` mode renders services + aggregate availability + simple request & Demo Checkout drawer; `DIRECT` mode preserves verified technician discovery).

```powershell
cd customer_web
npm install
# Optional: set VITE_API_BASE_URL in .env (defaults to http://127.0.0.1:8000/api/v1)
npm run dev -- --port 5174
```

Open `http://localhost:5174`.

Build verification:

```powershell
cd customer_web
npm run build
```

---

## 4. Flutter Mobile App (`mobile_app/`)

### 4.1 Install packages & run

```powershell
cd mobile_app
flutter pub get
flutter run
```

API base URL in `mobile_app/lib/core/constants/api_constants.dart` automatically targets `http://10.0.2.2:8000/api/v1` on Android emulators and `http://127.0.0.1:8000/api/v1` on Web/Windows/iOS, or can be overridden via `--dart-define=API_BASE_URL=http://<LAN_IP>:8000/api/v1`.

### 4.2 Analyze & run widget tests

```powershell
cd mobile_app
flutter analyze
flutter test
```

---

## 5. Common Issues

| Issue | Solution |
|---|---|
| `409 Conflict` when updating a booking as Support | Another Support officer currently owns the booking. Click **Claim / Takeover** first (`POST /api/v1/bookings/{id}/claim/` with `takeover=true`). |
| Demo Checkout disabled (`503`) | Set `ENABLE_DEMO_PAYMENTS=True` in `backend/.env` for local development. |
| Technician does not appear in Support assignment list | Verify technician `verification_status == VERIFIED`, `is_active == True`, service offering & Ghorahi area added, and Mon–Sun working schedule matches. |
| CORS error from `admin_portal` or `customer_web` | Ensure Vite runs on default ports (`5173` / `5174`) allowed in `config/settings/development.py` `CORS_ALLOWED_ORIGINS`. |
