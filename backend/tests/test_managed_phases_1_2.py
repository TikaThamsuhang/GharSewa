"""Phase 1 & Phase 2 tests: Business model configuration & Customer Support role/permissions."""
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.test import override_settings
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import UserRole
from apps.admin_ops.models import BusinessModel, CommissionBasis, PlatformConfiguration

User = get_user_model()


class ManagedPhase1And2Tests(APITestCase):
    """Verify default MANAGED mode, Admin config controls, and Support role boundaries."""

    def setUp(self):
        self.admin = User.objects.create_superuser(
            phone_number="9841000799",
            password="AdminPassword123!",
        )
        self.customer = User.objects.create_user(
            phone_number="9841000701",
            password="StrongPassword123!",
            first_name="Sita",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.technician = User.objects.create_user(
            phone_number="9841000702",
            password="StrongPassword123!",
            first_name="Ramesh",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )

    def test_public_config_defaults_to_managed_and_blocks_direct_technician_discovery(self):
        cfg_resp = self.client.get(reverse("public-config"))
        self.assertEqual(cfg_resp.status_code, status.HTTP_200_OK)
        data = cfg_resp.json()["data"]
        self.assertEqual(data["active_business_model"], BusinessModel.MANAGED)
        self.assertTrue(data["managed_services_enabled"])
        self.assertFalse(data["direct_marketplace_enabled"])

        # Direct technician discovery is blocked under MANAGED mode
        public_list = self.client.get(reverse("technicians:public-list"))
        self.assertEqual(public_list.status_code, status.HTTP_403_FORBIDDEN)

        # Activating DIRECT via settings restores Direct discovery
        with override_settings(ACTIVE_BUSINESS_MODEL="DIRECT"):
            direct_list = self.client.get(reverse("technicians:public-list"))
            self.assertEqual(direct_list.status_code, status.HTTP_200_OK)

    def test_admin_config_and_customer_support_role_permissions(self):
        # Cannot self-register as CUSTOMER_SUPPORT
        reg_resp = self.client.post(
            reverse("accounts:register"),
            {
                "phone_number": "9841000750",
                "password": "StrongPassword123!",
                "role": "CUSTOMER_SUPPORT",
            },
            format="json",
        )
        self.assertEqual(reg_resp.status_code, status.HTTP_400_BAD_REQUEST)

        # Non-admin cannot access admin config or create support staff
        self.client.force_authenticate(user=self.customer)
        self.assertEqual(
            self.client.get(reverse("admin_ops:platform-config")).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Admin updates PlatformConfiguration & creates Customer Support account
        self.client.force_authenticate(user=self.admin)
        create_support = self.client.post(
            reverse("admin_ops:support-user-create"),
            {
                "phone_number": "9841000710",
                "password": "SupportPassword123!",
                "first_name": "Anjana",
                "last_name": "KC",
            },
            format="json",
        )
        self.assertEqual(create_support.status_code, status.HTTP_201_CREATED)
        self.assertEqual(create_support.json()["data"]["role"], UserRole.CUSTOMER_SUPPORT)

        patch_cfg = self.client.patch(
            reverse("admin_ops:platform-config"),
            {
                "active_business_model": BusinessModel.DIRECT,
                "commission_basis": CommissionBasis.LABOUR_ONLY,
            },
            format="json",
        )
        self.assertEqual(patch_cfg.status_code, status.HTTP_200_OK)
        self.assertEqual(PlatformConfiguration.objects.get(config_key="default").commission_basis, CommissionBasis.LABOUR_ONLY)

        # Customer Support CANNOT access Admin-only config, user suspension, or audit logs
        support_user = User.objects.get(phone_number="+9779841000710")
        self.client.force_authenticate(user=support_user)
        self.assertEqual(
            self.client.get(reverse("admin_ops:platform-config")).status_code,
            status.HTTP_403_FORBIDDEN,
        )
        self.assertEqual(
            self.client.get(reverse("admin_ops:audit-logs")).status_code,
            status.HTTP_403_FORBIDDEN,
        )
        self.assertEqual(
            self.client.post(
                reverse("admin_ops:user-toggle-active", args=[self.customer.id]),
                {"is_active": False, "reason": "Unauthorized"},
                format="json",
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )
