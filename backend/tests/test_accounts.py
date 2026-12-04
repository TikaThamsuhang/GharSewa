"""Automated tests for Stage B: registration, phone OTP verification, JWT auth, and profile."""
from datetime import timedelta
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import OTPPurpose, PhoneOTP, UserRole

User = get_user_model()


class AccountsAuthTests(APITestCase):
    """End-to-end API tests for GHARSEWA authentication and OTP workflows."""

    def setUp(self):
        self.register_url = reverse("accounts:register")
        self.verify_phone_url = reverse("accounts:verify-phone")
        self.resend_otp_url = reverse("accounts:resend-otp")
        self.login_url = reverse("accounts:login")
        self.refresh_url = reverse("accounts:token-refresh")
        self.logout_url = reverse("accounts:logout")
        self.me_url = reverse("accounts:me")
        self.change_password_url = reverse("accounts:password-change")

    def _register_and_capture_otp(self, phone="9841000010", role=UserRole.CUSTOMER, email=None):
        captured = {}

        def capture_dispatch(phone_number, code, purpose):
            captured["phone_number"] = phone_number
            captured["code"] = code
            captured["purpose"] = purpose

        payload = {
            "phone_number": phone,
            "password": "StrongPassword123!",
            "first_name": "Ram",
            "last_name": "Pun",
            "role": role,
        }
        if email is not None:
            payload["email"] = email

        with patch("apps.accounts.services._dispatch_otp", side_effect=capture_dispatch):
            response = self.client.post(self.register_url, payload, format="json")
        return response, captured.get("code")

    def test_register_customer_success_and_otp_hashed(self):
        response, otp_code = self._register_and_capture_otp(phone="9841000011")
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        body = response.json()
        self.assertTrue(body["success"])
        self.assertEqual(body["data"]["user"]["phone_number"], "+9779841000011")
        self.assertEqual(body["data"]["user"]["role"], UserRole.CUSTOMER)
        self.assertFalse(body["data"]["user"]["phone_verified"])

        otp_record = PhoneOTP.objects.get(user__phone_number="+9779841000011")
        self.assertEqual(len(otp_code), 6)
        self.assertNotEqual(otp_record.code_hash, otp_code)

    def test_register_technician_success(self):
        response, _ = self._register_and_capture_otp(phone="9841000012", role=UserRole.TECHNICIAN)
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.json()["data"]["user"]["role"], UserRole.TECHNICIAN)

    def test_cannot_self_register_as_admin(self):
        response = self.client.post(
            self.register_url,
            {
                "phone_number": "9841000013",
                "password": "StrongPassword123!",
                "role": UserRole.ADMIN,
            },
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(response.json()["success"])
        self.assertEqual(response.json()["error"]["field"], "role")

    def test_duplicate_phone_and_email_rejected(self):
        self._register_and_capture_otp(phone="9841000014", email="ram@example.com")

        dup_phone = self.client.post(
            self.register_url,
            {"phone_number": "+9779841000014", "password": "StrongPassword123!"},
            format="json",
        )
        self.assertEqual(dup_phone.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(dup_phone.json()["error"]["code"], "PHONE_ALREADY_REGISTERED")

        dup_email = self.client.post(
            self.register_url,
            {"phone_number": "9841000015", "password": "StrongPassword123!", "email": "RAM@example.com"},
            format="json",
        )
        self.assertEqual(dup_email.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(dup_email.json()["error"]["code"], "EMAIL_ALREADY_REGISTERED")

    def test_unverified_user_cannot_login_until_otp_verified(self):
        reg_resp, otp_code = self._register_and_capture_otp(phone="9841000016")
        self.assertEqual(reg_resp.status_code, status.HTTP_201_CREATED)

        blocked_login = self.client.post(
            self.login_url,
            {"phone_number": "9841000016", "password": "StrongPassword123!"},
            format="json",
        )
        self.assertEqual(blocked_login.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(blocked_login.json()["error"]["code"], "PHONE_NOT_VERIFIED")

        verify_resp = self.client.post(
            self.verify_phone_url,
            {"phone_number": "9841000016", "otp": otp_code},
            format="json",
        )
        self.assertEqual(verify_resp.status_code, status.HTTP_200_OK)
        verify_data = verify_resp.json()["data"]
        self.assertTrue(verify_data["user"]["phone_verified"])
        self.assertIn("access", verify_data["tokens"])
        self.assertIn("refresh", verify_data["tokens"])

        ok_login = self.client.post(
            self.login_url,
            {"phone_number": "9841000016", "password": "StrongPassword123!"},
            format="json",
        )
        self.assertEqual(ok_login.status_code, status.HTTP_200_OK)
        self.assertIn("access", ok_login.json()["data"]["tokens"])

    def test_wrong_otp_locks_after_max_attempts(self):
        _, otp_code = self._register_and_capture_otp(phone="9841000017")
        wrong_code = "000000" if otp_code != "000000" else "999999"

        for _ in range(5):
            resp = self.client.post(
                self.verify_phone_url,
                {"phone_number": "9841000017", "otp": wrong_code},
                format="json",
            )
            self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
            self.assertEqual(resp.json()["error"]["code"], "INVALID_OTP")

        # Even the real OTP should now be rejected because max attempts invalidated it
        after_lock = self.client.post(
            self.verify_phone_url,
            {"phone_number": "9841000017", "otp": otp_code},
            format="json",
        )
        self.assertEqual(after_lock.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(after_lock.json()["error"]["code"], "OTP_EXPIRED")

    def test_expired_otp_rejected(self):
        _, otp_code = self._register_and_capture_otp(phone="9841000018")
        PhoneOTP.objects.filter(user__phone_number="+9779841000018").update(
            expires_at=timezone.now() - timedelta(minutes=1)
        )

        resp = self.client.post(
            self.verify_phone_url,
            {"phone_number": "9841000018", "otp": otp_code},
            format="json",
        )
        self.assertEqual(resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(resp.json()["error"]["code"], "OTP_EXPIRED")

    def test_resend_otp_enforces_cooldown_and_invalidates_old_code(self):
        _, first_otp = self._register_and_capture_otp(phone="9841000019")

        # Immediate resend hits 60s cooldown
        too_soon = self.client.post(
            self.resend_otp_url,
            {"phone_number": "9841000019"},
            format="json",
        )
        self.assertEqual(too_soon.status_code, status.HTTP_429_TOO_MANY_REQUESTS)
        self.assertEqual(too_soon.json()["error"]["code"], "OTP_COOLDOWN")

        # Age the previous OTP past cooldown
        PhoneOTP.objects.filter(user__phone_number="+9779841000019").update(
            created_at=timezone.now() - timedelta(seconds=65)
        )

        captured = {}
        with patch(
            "apps.accounts.services._dispatch_otp",
            side_effect=lambda p, c, purpose: captured.update({"code": c}),
        ):
            resend_ok = self.client.post(
                self.resend_otp_url,
                {"phone_number": "9841000019"},
                format="json",
            )
        self.assertEqual(resend_ok.status_code, status.HTTP_200_OK)
        second_otp = captured["code"]

        if first_otp != second_otp:
            old_attempt = self.client.post(
                self.verify_phone_url,
                {"phone_number": "9841000019", "otp": first_otp},
                format="json",
            )
            self.assertEqual(old_attempt.status_code, status.HTTP_400_BAD_REQUEST)

        new_attempt = self.client.post(
            self.verify_phone_url,
            {"phone_number": "9841000019", "otp": second_otp},
            format="json",
        )
        self.assertEqual(new_attempt.status_code, status.HTTP_200_OK)

    def test_suspended_user_cannot_login(self):
        User.objects.create_user(
            phone_number="9841000020",
            password="StrongPassword123!",
            phone_verified=True,
            is_active=False,
        )
        resp = self.client.post(
            self.login_url,
            {"phone_number": "9841000020", "password": "StrongPassword123!"},
            format="json",
        )
        self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(resp.json()["error"]["code"], "ACCOUNT_SUSPENDED")

    def test_token_refresh_and_logout_blacklists_token(self):
        User.objects.create_user(
            phone_number="9841000021",
            password="StrongPassword123!",
            phone_verified=True,
        )
        login_resp = self.client.post(
            self.login_url,
            {"phone_number": "9841000021", "password": "StrongPassword123!"},
            format="json",
        )
        tokens = login_resp.json()["data"]["tokens"]

        refresh_resp = self.client.post(
            self.refresh_url,
            {"refresh": tokens["refresh"]},
            format="json",
        )
        self.assertEqual(refresh_resp.status_code, status.HTTP_200_OK)
        self.assertTrue(refresh_resp.json()["success"])
        rotated_refresh = refresh_resp.json()["data"]["refresh"]
        access = refresh_resp.json()["data"]["access"]

        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {access}")
        logout_resp = self.client.post(
            self.logout_url,
            {"refresh": rotated_refresh},
            format="json",
        )
        self.assertEqual(logout_resp.status_code, status.HTTP_200_OK)

        # Blacklisted refresh token must be rejected
        reuse_resp = self.client.post(
            self.refresh_url,
            {"refresh": rotated_refresh},
            format="json",
        )
        self.assertEqual(reuse_resp.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_me_endpoint_and_role_escalation_blocked(self):
        user = User.objects.create_user(
            phone_number="9841000022",
            password="StrongPassword123!",
            first_name="Hari",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.client.force_authenticate(user=user)

        get_resp = self.client.get(self.me_url)
        self.assertEqual(get_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(get_resp.json()["data"]["first_name"], "Hari")

        patch_resp = self.client.patch(
            self.me_url,
            {
                "first_name": "Hari Bahadur",
                "email": "hari@example.com",
                "role": UserRole.ADMIN,
                "is_staff": True,
            },
            format="json",
        )
        self.assertEqual(patch_resp.status_code, status.HTTP_200_OK)
        user.refresh_from_db()
        self.assertEqual(user.first_name, "Hari Bahadur")
        self.assertEqual(user.email, "hari@example.com")
        self.assertEqual(user.role, UserRole.CUSTOMER)
        self.assertFalse(user.is_staff)

    def test_change_password_success_and_wrong_old_password(self):
        user = User.objects.create_user(
            phone_number="9841000023",
            password="OldPassword123!",
            phone_verified=True,
        )
        self.client.force_authenticate(user=user)

        bad_resp = self.client.post(
            self.change_password_url,
            {"old_password": "WrongPassword!", "new_password": "NewStrongPassword456!"},
            format="json",
        )
        self.assertEqual(bad_resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(bad_resp.json()["error"]["code"], "INVALID_PASSWORD")

        ok_resp = self.client.post(
            self.change_password_url,
            {"old_password": "OldPassword123!", "new_password": "NewStrongPassword456!"},
            format="json",
        )
        self.assertEqual(ok_resp.status_code, status.HTTP_200_OK)

        # Verify new password works for login
        self.client.force_authenticate(user=None)
        login_resp = self.client.post(
            self.login_url,
            {"phone_number": "9841000023", "password": "NewStrongPassword456!"},
            format="json",
        )
        self.assertEqual(login_resp.status_code, status.HTTP_200_OK)

    def test_admin_login_accepts_10_digit_and_e164_phone_formats(self):
        User.objects.create_superuser(
            phone_number="9841000088",
            password="AdminPassword123!",
        )
        # 10-digit local format
        res_local = self.client.post(
            "/admin/login/",
            {"username": "9841000088", "password": "AdminPassword123!"},
        )
        self.assertEqual(res_local.status_code, status.HTTP_302_FOUND)
        self.client.logout()

        # E.164 format
        res_e164 = self.client.post(
            "/admin/login/",
            {"username": "+9779841000088", "password": "AdminPassword123!"},
        )
        self.assertEqual(res_e164.status_code, status.HTTP_302_FOUND)
