# GHARSEWA — Setup Guide
*Document version: 1.0 | 2026-11-27*

---

## Prerequisites

| Tool | Required Version | Status |
|------|----------------|--------|
| Python | 3.11+ | ✅ 3.11.5 (Anaconda) |
| PostgreSQL | 16+ | ✅ 17.4 |
| Git | Any | ✅ 2.40.1 |
| Flutter | 3.19+ | ❌ Install required |
| Dart | Bundled with Flutter | ❌ Install with Flutter |

---

## 1. Backend Setup

### 1.1 Clone the repository

```bash
git clone <repo-url> GharSewa
cd GharSewa
```

### 1.2 Create a Python virtual environment

```bash
cd backend
python -m venv .venv

# Windows
.venv\Scripts\activate

# macOS/Linux
source .venv/bin/activate
```

### 1.3 Install dependencies

```bash
pip install -r requirements/development.txt
```

### 1.4 Configure environment variables

```bash
# Copy the example env file
copy .env.example .env  # Windows
cp .env.example .env    # macOS/Linux
```

Edit `.env` with your local values (see section 1.5).

### 1.5 Environment variables reference

```env
# Django
SECRET_KEY=your-secret-key-here
DEBUG=True
ALLOWED_HOSTS=localhost,127.0.0.1

# Database
DB_NAME=gharsewa
DB_USER=gharsewa_user
DB_PASSWORD=your-password
DB_HOST=localhost
DB_PORT=5432

# JWT
JWT_ACCESS_TOKEN_LIFETIME_MINUTES=60
JWT_REFRESH_TOKEN_LIFETIME_DAYS=14

# Media storage (local for development)
MEDIA_URL=/media/
MEDIA_ROOT=media/

# Firebase (Phase 1: optional for testing)
FIREBASE_CREDENTIALS_PATH=
```

### 1.6 Create the PostgreSQL database

```bash
# Open psql (PostgreSQL must be in PATH)
psql -U postgres

# Inside psql:
CREATE USER gharsewa_user WITH PASSWORD 'your-password';
CREATE DATABASE gharsewa OWNER gharsewa_user;
GRANT ALL PRIVILEGES ON DATABASE gharsewa TO gharsewa_user;
\q
```

### 1.7 Run migrations

```bash
python manage.py migrate
```

### 1.8 Create a superuser (admin)

```bash
python manage.py createsuperuser
```

### 1.9 Run the development server

```bash
python manage.py runserver
```

Backend available at: http://localhost:8000  
Admin dashboard: http://localhost:8000/admin/  
API root: http://localhost:8000/api/v1/

---

## 2. Flutter Setup

### 2.1 Install Flutter SDK

1. Download from https://docs.flutter.dev/get-started/install/windows
2. Extract to `C:\flutter` (recommended)
3. Add `C:\flutter\bin` to your Windows user PATH
4. Restart your terminal

### 2.2 Verify Flutter installation

```bash
flutter doctor
```

Resolve any issues reported by `flutter doctor` before proceeding.

### 2.3 Install dependencies

```bash
cd mobile_app
flutter pub get
```

### 2.4 Configure API base URL

Edit `mobile_app/lib/core/constants/api_constants.dart`:

```dart
// Development (local backend)
static const String baseUrl = 'http://10.0.2.2:8000/api/v1';  // Android emulator
// static const String baseUrl = 'http://localhost:8000/api/v1';  // iOS simulator
```

### 2.5 Run the Flutter app

```bash
cd mobile_app
flutter run
```

---

## 3. Admin Operations Portal Setup (`admin_portal/`)

### 3.1 Install Node dependencies

Requires Node.js 20+.

```bash
cd admin_portal
npm install
```

### 3.2 Configure environment variables

Copy `.env.example` to `.env` if you need a custom backend API URL (defaults to `http://127.0.0.1:8000/api/v1`):

```bash
copy .env.example .env  # Windows
cp .env.example .env    # macOS/Linux
```

### 3.3 Run the Admin Portal dev server

Ensure the Django backend (`python manage.py runserver`) is running, then:

```bash
cd admin_portal
npm run dev
```

Open `http://localhost:5173` and sign in with an `ADMIN`-role account (`ADMIN` phone number + password).

### 3.4 Lint and production build

```bash
cd admin_portal
npm run lint
npm run build
```

---

## 4. Running Tests

### Backend tests

```bash
cd backend
python manage.py test
```

### With coverage

```bash
pip install coverage
coverage run manage.py test
coverage report
```

---

## 5. Common Issues

| Issue | Solution |
|-------|----------|
| `psql` not found | Add `C:\Program Files\PostgreSQL\17\bin` to PATH |
| `ModuleNotFoundError` for Django | Activate the venv: `.venv\Scripts\activate` |
| Database connection refused | Check PostgreSQL service is running |
| Flutter not found | Add `C:\flutter\bin` to PATH and restart terminal |
| `flutter doctor` shows Android SDK missing | Install Android Studio and Android SDK |
