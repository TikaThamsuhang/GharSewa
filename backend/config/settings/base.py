"""
Base settings for the GHARSEWA backend.
Shared across development and production environments.
"""
from datetime import timedelta
from pathlib import Path
import environ

# Build paths inside the project like this: BASE_DIR / "subdir"
BASE_DIR = Path(__file__).resolve().parent.parent.parent

env = environ.Env(
    DEBUG=(bool, False),
    ALLOWED_HOSTS=(list, ["localhost", "127.0.0.1"]),
    CORS_ALLOWED_ORIGINS=(list, []),
    JWT_ACCESS_TOKEN_LIFETIME_MINUTES=(int, 60),
    JWT_REFRESH_TOKEN_LIFETIME_DAYS=(int, 14),
    OTP_BACKEND=(str, "console"),
    REQUIRE_PHONE_VERIFICATION_FOR_LOGIN=(bool, True),
)

env_file = BASE_DIR / ".env"
if env_file.exists():
    environ.Env.read_env(str(env_file))

SECRET_KEY = env("SECRET_KEY")
DEBUG = env("DEBUG")
ALLOWED_HOSTS = env("ALLOWED_HOSTS")

# Application definition
DJANGO_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
]

THIRD_PARTY_APPS = [
    "rest_framework",
    "rest_framework_simplejwt",
    "rest_framework_simplejwt.token_blacklist",
    "corsheaders",
    "django_filters",
    "drf_spectacular",
]

LOCAL_APPS = [
    "common.apps.CommonConfig",
    "apps.accounts.apps.AccountsConfig",
    "apps.customers.apps.CustomersConfig",
    "apps.technicians.apps.TechniciansConfig",
    "apps.services.apps.ServicesConfig",
    "apps.bookings.apps.BookingsConfig",
    "apps.quotations.apps.QuotationsConfig",
    "apps.reviews.apps.ReviewsConfig",
    "apps.complaints.apps.ComplaintsConfig",
    "apps.payments.apps.PaymentsConfig",
    "apps.notifications.apps.NotificationsConfig",
    "apps.admin_ops.apps.AdminOpsConfig",
]

INSTALLED_APPS = DJANGO_APPS + THIRD_PARTY_APPS + LOCAL_APPS

MIDDLEWARE = [
    "corsheaders.middleware.CorsMiddleware",
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "config.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    },
]

WSGI_APPLICATION = "config.wsgi.application"
ASGI_APPLICATION = "config.asgi.application"

# Database — PostgreSQL
DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.postgresql",
        "NAME": env("DB_NAME", default="gharsewa"),
        "USER": env("DB_USER", default="gharsewa_user"),
        "PASSWORD": env("DB_PASSWORD", default=""),
        "HOST": env("DB_HOST", default="localhost"),
        "PORT": env("DB_PORT", default="5432"),
    }
}

# Custom User Model (defined before first migration)
AUTH_USER_MODEL = "accounts.User"
AUTHENTICATION_BACKENDS = ["apps.accounts.backends.NepalPhoneAuthBackend"]

# Password validation
AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator"},
    {"NAME": "django.contrib.auth.password_validation.MinimumLengthValidator", "OPTIONS": {"min_length": 8}},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
    {"NAME": "django.contrib.auth.password_validation.NumericPasswordValidator"},
]

# Internationalization — Nepal Timezone
LANGUAGE_CODE = "en-us"
TIME_ZONE = "Asia/Kathmandu"
USE_I18N = True
USE_TZ = True

# Static & Media files
STATIC_URL = "/static/"
STATIC_ROOT = BASE_DIR / "staticfiles"

MEDIA_URL = env("MEDIA_URL", default="/media/")
MEDIA_ROOT = BASE_DIR / env("MEDIA_ROOT", default="media")
PRIVATE_STORAGE_ROOT = BASE_DIR / env("PRIVATE_STORAGE_ROOT", default="private_media")

DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

# Django REST Framework
REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": (
        "rest_framework_simplejwt.authentication.JWTAuthentication",
    ),
    "DEFAULT_PERMISSION_CLASSES": (
        "rest_framework.permissions.IsAuthenticated",
    ),
    "DEFAULT_FILTER_BACKENDS": (
        "django_filters.rest_framework.DjangoFilterBackend",
        "rest_framework.filters.SearchFilter",
        "rest_framework.filters.OrderingFilter",
    ),
    "DEFAULT_PAGINATION_CLASS": "common.pagination.StandardPagination",
    "PAGE_SIZE": 20,
    "EXCEPTION_HANDLER": "common.exceptions.custom_exception_handler",
    "DEFAULT_SCHEMA_CLASS": "drf_spectacular.openapi.AutoSchema",
}

# SimpleJWT
SIMPLE_JWT = {
    "ACCESS_TOKEN_LIFETIME": timedelta(minutes=env("JWT_ACCESS_TOKEN_LIFETIME_MINUTES")),
    "REFRESH_TOKEN_LIFETIME": timedelta(days=env("JWT_REFRESH_TOKEN_LIFETIME_DAYS")),
    "ROTATE_REFRESH_TOKENS": True,
    "BLACKLIST_AFTER_ROTATION": True,
    "AUTH_HEADER_TYPES": ("Bearer",),
    "USER_ID_FIELD": "id",
    "USER_ID_CLAIM": "user_id",
}

# OpenAPI / Swagger Docs
SPECTACULAR_SETTINGS = {
    "TITLE": "GHARSEWA API",
    "DESCRIPTION": "Home Services Managed & Marketplace API for Ghorahi, Dang, Nepal.",
    "VERSION": "2.0.0",
    "SERVE_INCLUDE_SCHEMA": False,
    "ENUM_NAME_OVERRIDES": {
        "BookingStatusEnum": "apps.bookings.models.BookingStatus",
        "QuotationStatusEnum": "apps.quotations.models.QuotationStatus",
        "PaymentStatusEnum": "apps.payments.models.PaymentStatus",
        "ComplaintStatusEnum": "apps.complaints.models.ComplaintStatus",
        "PayoutStatusEnum": "apps.payments.models.PayoutStatus",
        "EarningStatusEnum": "apps.payments.models.EarningStatus",
        "AssignmentStatusEnum": "apps.bookings.models.AssignmentStatus",
        "VerificationStatusEnum": "apps.technicians.models.TechnicianVerificationStatus",
        "PaymentMethodEnum": "apps.payments.models.PaymentMethod",
        "OnlinePaymentMethodEnum": "apps.payments.serializers.ONLINE_PAYMENT_METHOD_CHOICES",
        "PayoutMethodTypeEnum": "apps.payments.models.PayoutMethodType",
        "UserRoleEnum": "apps.accounts.models.UserRole",
        "DecisionChannelEnum": [
            ("APP", "APP"),
            ("WEB", "WEB"),
            ("WHATSAPP", "WHATSAPP"),
            ("PHONE", "PHONE"),
            ("IN_PERSON", "IN_PERSON"),
            ("INTERNAL", "INTERNAL"),
        ],
        "SupportCommChannelEnum": [
            ("WHATSAPP", "WHATSAPP"),
            ("PHONE", "PHONE"),
            ("IN_PERSON", "IN_PERSON"),
            ("APP", "APP"),
            ("INTERNAL", "INTERNAL"),
        ],
    },
}

# GHARSEWA Domain Settings
OTP_BACKEND = env("OTP_BACKEND")
REQUIRE_PHONE_VERIFICATION_FOR_LOGIN = env("REQUIRE_PHONE_VERIFICATION_FOR_LOGIN")
CORS_ALLOWED_ORIGINS = env("CORS_ALLOWED_ORIGINS")
ENABLE_DEMO_PAYMENTS = env.bool("ENABLE_DEMO_PAYMENTS", default=False)
ACTIVE_BUSINESS_MODEL = env("ACTIVE_BUSINESS_MODEL", default="MANAGED")
SUPPORT_PHONE_NUMBER = env("SUPPORT_PHONE_NUMBER", default="+9779810742182")
SUPPORT_WHATSAPP_NUMBER = env("SUPPORT_WHATSAPP_NUMBER", default="+9779810742182")
