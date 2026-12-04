"""Foundation tests: custom User model, Nepal phone validator, and health check."""
from django.contrib.auth import get_user_model
from django.core.exceptions import ValidationError
from django.test import TestCase
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import UserRole
from common.validators import normalize_nepal_phone

User = get_user_model()


class NepalPhoneValidatorTests(TestCase):
    """Verify Nepalese mobile phone normalization and validation rules."""

    def test_normalizes_10_digit_number(self):
        self.assertEqual(normalize_nepal_phone("9841234567"), "+9779841234567")
        self.assertEqual(normalize_nepal_phone("9741234567"), "+9779741234567")
        self.assertEqual(normalize_nepal_phone("9611234567"), "+9779611234567")

    def test_normalizes_country_code_variants(self):
        self.assertEqual(normalize_nepal_phone("+977 984-123-4567"), "+9779841234567")
        self.assertEqual(normalize_nepal_phone("9779841234567"), "+9779841234567")
        self.assertEqual(normalize_nepal_phone("009779841234567"), "+9779841234567")

    def test_rejects_invalid_phone_numbers(self):
        invalid_numbers = [
            "",
            "12345",
            "9541234567",     # Invalid prefix
            "984123456",      # Too short
            "98412345678",    # Too long
            "+919841234567",  # Non-Nepal country code
            "98412abc67",     # Letters
        ]
        for number in invalid_numbers:
            with self.subTest(number=number):
                with self.assertRaises(ValidationError):
                    normalize_nepal_phone(number)


class CustomUserModelTests(TestCase):
    """Verify custom User model creation, roles, and optional email handling."""

    def test_create_customer_user_normalizes_phone(self):
        user = User.objects.create_user(
            phone_number="9841000001",
            password="StrongPassword123!",
            first_name="Sita",
            last_name="Thapa",
        )
        self.assertEqual(user.phone_number, "+9779841000001")
        self.assertEqual(user.role, UserRole.CUSTOMER)
        self.assertFalse(user.phone_verified)
        self.assertTrue(user.is_active)
        self.assertIsNone(user.email)
        self.assertTrue(user.check_password("StrongPassword123!"))

    def test_multiple_users_without_email_allowed(self):
        u1 = User.objects.create_user(phone_number="9841000002", password="StrongPassword123!", email="")
        u2 = User.objects.create_user(phone_number="9841000003", password="StrongPassword123!")
        self.assertIsNone(u1.email)
        self.assertIsNone(u2.email)

    def test_create_superuser(self):
        admin = User.objects.create_superuser(
            phone_number="9841000099",
            password="AdminPassword123!",
        )
        self.assertEqual(admin.role, UserRole.ADMIN)
        self.assertTrue(admin.is_staff)
        self.assertTrue(admin.is_superuser)
        self.assertTrue(admin.phone_verified)


class HealthCheckEndpointTests(APITestCase):
    """Verify /api/v1/health/ returns healthy status and DB connectivity."""

    def test_health_check_returns_200(self):
        url = reverse("health-check")
        response = self.client.get(url)
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(
            response.json(),
            {
                "success": True,
                "data": {
                    "status": "healthy",
                    "service": "gharsewa-api",
                    "database": "connected",
                },
            },
        )
