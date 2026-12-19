"""Idempotent development demo data seeder for live UI walkthroughs across all roles."""
from datetime import timedelta
from decimal import Decimal

from django.conf import settings
from django.core.management import call_command
from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from apps.accounts.models import User, UserRole
from apps.admin_ops.models import BusinessModel, CommissionBasis, PlatformConfiguration
from apps.bookings import services as booking_services
from apps.bookings.models import (
    Booking,
    BookingActivityLog,
    BookingBusinessModel,
    BookingSourceChannel,
    BookingStatus,
    BookingType,
    UrgencyLevel,
)
from apps.customers.models import Address
from apps.payments import services as payment_services
from apps.payments.models import PaymentMethod, PayoutMethodType, TechnicianPayoutMethod
from apps.quotations import services as quotation_services
from apps.services.models import Service
from apps.technicians.models import (
    DayOfWeek,
    TechnicianProfile,
    TechnicianService,
    TechnicianServiceArea,
    TechnicianVerificationStatus,
    TechnicianWorkingSchedule,
)


class Command(BaseCommand):
    help = "Idempotently seed GHARSEWA dev accounts, Ghorahi services/schedules, and sample Managed bookings."

    def add_arguments(self, parser):
        parser.add_argument(
            "--password",
            default="DemoPass123!",
            help="Password assigned to newly created demo accounts (default: DemoPass123!).",
        )

    @transaction.atomic
    def handle(self, *args, **options):
        password = options["password"]

        call_command("seed_categories", stdout=self.stdout)

        cfg, _ = PlatformConfiguration.objects.get_or_create(
            config_key="default",
            defaults={
                "active_business_model": BusinessModel.MANAGED,
                "commission_rate_percent": Decimal("5.00"),
                "commission_basis": CommissionBasis.FULL_AMOUNT,
                "payout_day_of_week": "MONDAY",
                "support_phone": "+9779810742182",
                "support_whatsapp": "+9779810742182",
            },
        )
        self.stdout.write(f"Platform config ready: {cfg.active_business_model} ({cfg.commission_rate_percent}%)")

        admin = self._ensure_user("+9779800000001", UserRole.ADMIN, "GharSewa", "Admin", password, staff=True)
        support = self._ensure_user("+9779800000002", UserRole.CUSTOMER_SUPPORT, "Asha", "Support", password)
        cust1 = self._ensure_user("+9779800000003", UserRole.CUSTOMER, "Sita", "Pun", password)
        cust2 = self._ensure_user("+9779800000004", UserRole.CUSTOMER, "Nabin", "KC", password)

        addr1, _ = Address.objects.get_or_create(
            user=cust1,
            label="Home",
            defaults={
                "street_address": "Tulsipur Chowk, Ward 15",
                "ward_number": 15,
                "city": "Ghorahi",
                "district": "Dang",
                "province": "Lumbini",
                "latitude": Decimal("28.040910"),
                "longitude": Decimal("82.487230"),
                "is_default": True,
            },
        )
        Address.objects.get_or_create(
            user=cust1,
            label="Office",
            defaults={
                "street_address": "Shahid Gate Road, Ward 14",
                "ward_number": 14,
                "city": "Ghorahi",
                "district": "Dang",
                "province": "Lumbini",
                "latitude": Decimal("28.043120"),
                "longitude": Decimal("82.491010"),
                "is_default": False,
            },
        )
        addr2, _ = Address.objects.get_or_create(
            user=cust2,
            label="Home",
            defaults={
                "street_address": "Bharatpur Tole, Ward 10",
                "ward_number": 10,
                "city": "Ghorahi",
                "district": "Dang",
                "province": "Lumbini",
                "latitude": Decimal("28.051200"),
                "longitude": Decimal("82.482900"),
                "is_default": True,
            },
        )

        # Technicians
        tech1_user = self._ensure_user("+9779800000005", UserRole.TECHNICIAN, "Hari", "Oli", password)
        tech1 = self._setup_technician(
            tech1_user,
            status=TechnicianVerificationStatus.VERIFIED,
            bio="Senior plumbing & water pump specialist serving Ghorahi.",
            years=7,
            service_names=["Tap & Mixer Repair", "Pipe Leak Repair", "Water Motor Repair & Rewinding"],
            wards=[14, 15],
            payout_type=PayoutMethodType.ESEWA,
            payout_account="+9779800000005",
        )

        tech2_user = self._ensure_user("+9779800000006", UserRole.TECHNICIAN, "Ramesh", "Tharu", password)
        tech2 = self._setup_technician(
            tech2_user,
            status=TechnicianVerificationStatus.VERIFIED,
            bio="Certified electrical & AC technician for Dang households.",
            years=6,
            service_names=[
                "House Wiring & Fault Repair",
                "Switchboard & MCB Repair",
                "AC Servicing & Cleaning",
                "AC Gas Refill & Repair",
            ],
            wards=[10, 14, 15],
            payout_type=PayoutMethodType.BANK_TRANSFER,
            payout_account="01900123456789",
            bank_name="Nepal Investment Mega Bank",
        )

        tech3_user = self._ensure_user("+9779800000007", UserRole.TECHNICIAN, "Bikash", "Magar", password)
        self._setup_technician(
            tech3_user,
            status=TechnicianVerificationStatus.PENDING_VERIFICATION,
            bio="Experienced carpenter & door lock fitter.",
            years=4,
            service_names=["Door & Lock Repair", "Furniture & Wardrobe Repair"],
            wards=[15],
        )

        # 1. REQUESTED Managed booking in Support Queue
        if not Booking.objects.filter(problem_name="Demo: Leaking Kitchen Sink Valve").exists():
            svc_tap = self._pick_active_service("Tap & Mixer Repair")
            booking_services.support_create_booking(
                support_user=support,
                data={
                    "customer": cust1,
                    "service": svc_tap,
                    "address": addr1,
                    "booking_type": BookingType.QUOTE_REQUIRED,
                    "source_channel": BookingSourceChannel.WHATSAPP,
                    "problem_name": "Demo: Leaking Kitchen Sink Valve",
                    "description": "Constant dripping under sink trap whenever tap opens.",
                    "customer_notes": "Customer asked for afternoon visit via WhatsApp.",
                    "location_landmark": "Near New Road Temple",
                    "urgency": UrgencyLevel.HIGH,
                    "preferred_datetime": timezone.now() + timedelta(days=1),
                },
            )

        # 2. AWAITING_CUSTOMER_APPROVAL booking with itemized Price Estimate
        if not Booking.objects.filter(problem_name="Demo: Main MCB Tripping").exists():
            svc_mcb = self._pick_active_service("Switchboard & MCB Repair")
            TechnicianService.objects.get_or_create(
                technician=tech2,
                service=svc_mcb,
                defaults={"description": f"Professional {svc_mcb.name}", "min_price": Decimal("500.00"), "max_price": Decimal("2500.00"), "is_active": True},
            )
            b2 = booking_services.support_create_booking(
                support_user=support,
                data={
                    "customer": cust2,
                    "service": svc_mcb,
                    "address": addr2,
                    "booking_type": BookingType.QUOTE_REQUIRED,
                    "source_channel": BookingSourceChannel.PHONE,
                    "problem_name": "Demo: Main MCB Tripping",
                    "description": "32A main breaker trips whenever water pump starts.",
                    "urgency": UrgencyLevel.URGENT,
                },
            )
            booking_services.support_assign_technician(
                booking=b2,
                technician=tech2,
                support_user=support,
                note="Assigned Ramesh Tharu for electrical fault check.",
            )
            booking_services.accept_booking(booking=b2, actor_user=tech2_user, note="Tech confirmed via phone.")
            q2 = quotation_services.submit_quotation(
                booking=b2,
                actor_user=support,
                labour_cost=Decimal("900.00"),
                material_cost=Decimal("1500.00"),
                additional_cost=Decimal("0.00"),
                description="Replace 32A MCB breaker and tighten busbar terminal.",
                items=[
                    {
                        "name": "32A Havells MCB",
                        "description": "Double-pole main breaker",
                        "quantity": "1",
                        "unit": "pcs",
                        "unit_price": "1500.00",
                    }
                ],
                send_immediately=True,
                valid_until=timezone.now() + timedelta(hours=48),
            )
            if q2.status != "PENDING":
                quotation_services.support_send_estimate_to_customer(quotation=q2, support_user=support)

        # 3. AWAITING_PAYMENT booking ready for Demo Checkout
        if not Booking.objects.filter(problem_name="Demo: Overhead Water Tank Valve").exists():
            svc_pipe = self._pick_active_service("Pipe Leak Repair")
            b3 = self._create_progressed_booking(
                customer=cust1,
                address=addr1,
                service=svc_pipe,
                support=support,
                tech=tech1,
                problem_name="Demo: Overhead Water Tank Valve",
                total_amount=Decimal("1400.00"),
                labour_cost=Decimal("800.00"),
                material_cost=Decimal("600.00"),
            )
            booking_services.confirm_completion(booking=b3, customer_user=cust1)

        # 4. COMPLETED + PAID booking with 5% commission earning & Monday payout batch
        if not Booking.objects.filter(problem_name="Demo: AC Servicing & Gas Check").exists():
            svc_ac = self._pick_active_service("AC Servicing & Cleaning")
            b4 = self._create_progressed_booking(
                customer=cust1,
                address=addr1,
                service=svc_ac,
                support=support,
                tech=tech2,
                problem_name="Demo: AC Servicing & Gas Check",
                total_amount=Decimal("2000.00"),
                labour_cost=Decimal("1500.00"),
                material_cost=Decimal("500.00"),
            )
            b4 = booking_services.confirm_completion(booking=b4, customer_user=cust1)
            if getattr(settings, "ENABLE_DEMO_PAYMENTS", False):
                payment = payment_services.initiate_online_payment(
                    booking=b4,
                    customer_user=cust1,
                    payment_method=PaymentMethod.KHALTI,
                    idempotency_key="seed-demo-b4-init",
                )
                payment_services.verify_online_payment(
                    booking=b4,
                    customer_user=cust1,
                    payment_method=PaymentMethod.KHALTI,
                    transaction_reference=payment.transaction_reference,
                    outcome="SUCCESS",
                    idempotency_key="seed-demo-b4-verify",
                )
            else:
                payment_services.confirm_cash_payment(
                    booking=b4,
                    admin_user=admin,
                    notes="Seeded payment settlement (demo payments disabled).",
                    idempotency_key="seed-demo-b4-cash",
                )
            payment_services.generate_weekly_payouts(admin_user=admin, include_current_week=True)

        self.stdout.write(
            self.style.SUCCESS(
                "Demo seed complete! Password for all demo accounts: "
                f"{password} | Admin: +9779800000001 | Support: +9779800000002 | "
                "Customer: +9779800000003 | Tech: +9779800000005"
            )
        )

    def _pick_active_service(self, preferred_name: str) -> Service:
        svc = Service.objects.filter(
            name=preferred_name, is_active=True, category__is_active=True
        ).first()
        if svc:
            return svc
        fallback = Service.objects.filter(is_active=True, category__is_active=True).first()
        if fallback:
            return fallback
        raise RuntimeError("No active service exists in catalog to seed demo bookings.")

    def _ensure_user(self, phone: str, role: str, first: str, last: str, password: str, staff: bool = False) -> User:
        user, created = User.objects.get_or_create(
            phone_number=phone,
            defaults={
                "role": role,
                "first_name": first,
                "last_name": last,
                "phone_verified": True,
                "is_active": True,
                "is_staff": staff,
                "is_superuser": staff,
            },
        )
        if created:
            user.set_password(password)
            user.save()
        return user

    def _setup_technician(
        self,
        user: User,
        *,
        status: str,
        bio: str,
        years: int,
        service_names: list[str],
        wards: list[int],
        payout_type: str | None = None,
        payout_account: str = "",
        bank_name: str = "",
    ) -> TechnicianProfile:
        profile, _ = TechnicianProfile.objects.get_or_create(user=user)
        if profile.verification_status != status or not profile.bio:
            profile.bio = bio
            profile.years_experience = years
            profile.verification_status = status
            profile.is_available = True
            profile.verified_at = (
                timezone.now() if status == TechnicianVerificationStatus.VERIFIED else None
            )
            profile.save(
                update_fields=[
                    "bio",
                    "years_experience",
                    "verification_status",
                    "is_available",
                    "verified_at",
                    "updated_at",
                ]
            )
        for name in service_names:
            svc = Service.objects.filter(name=name).first()
            if svc:
                TechnicianService.objects.get_or_create(
                    technician=profile,
                    service=svc,
                    defaults={
                        "description": f"Professional {name} in Ghorahi",
                        "min_price": Decimal("500.00"),
                        "max_price": Decimal("2500.00"),
                    },
                )
        for ward in wards:
            TechnicianServiceArea.objects.get_or_create(
                technician=profile,
                city="Ghorahi",
                district="Dang",
                ward_number=ward,
            )
        for day_val, _ in DayOfWeek.choices:
            TechnicianWorkingSchedule.objects.get_or_create(
                technician=profile,
                day_of_week=day_val,
                defaults={"is_working": True, "start_time": "08:00:00", "end_time": "18:00:00"},
            )
        if payout_type and payout_account:
            is_bank = payout_type == PayoutMethodType.BANK_TRANSFER
            lookup = {
                "technician": profile,
                "method_type": payout_type,
                "account_number" if is_bank else "wallet_number": payout_account,
            }
            TechnicianPayoutMethod.objects.get_or_create(
                **lookup,
                defaults={
                    "account_holder_name": user.full_name,
                    "bank_name": bank_name,
                    "branch_name": "Ghorahi" if is_bank else "",
                    "is_default": True,
                    "is_active": True,
                },
            )
        return profile

    def _create_progressed_booking(
        self,
        *,
        customer: User,
        address: Address,
        service: Service,
        support: User,
        tech: TechnicianProfile,
        problem_name: str,
        total_amount: Decimal,
        labour_cost: Decimal,
        material_cost: Decimal,
    ) -> Booking:
        TechnicianService.objects.get_or_create(
            technician=tech,
            service=service,
            defaults={
                "description": f"Professional {service.name}",
                "min_price": Decimal("500.00"),
                "max_price": Decimal("2500.00"),
                "is_active": True,
            },
        )
        booking = booking_services.support_create_booking(
            support_user=support,
            data={
                "customer": customer,
                "service": service,
                "address": address,
                "booking_type": BookingType.QUOTE_REQUIRED,
                "source_channel": BookingSourceChannel.APP,
                "problem_name": problem_name,
                "description": f"Standard service request for {problem_name}",
                "urgency": UrgencyLevel.NORMAL,
            },
        )
        booking_services.support_assign_technician(booking=booking, technician=tech, support_user=support)
        booking_services.accept_booking(booking=booking, actor_user=tech.user)
        q = quotation_services.submit_quotation(
            booking=booking,
            actor_user=support,
            labour_cost=labour_cost,
            material_cost=material_cost,
            additional_cost=Decimal("0.00"),
            description=f"Estimate for {problem_name}",
            items=[
                {
                    "name": "Service Material",
                    "description": "Replacement parts",
                    "quantity": "1",
                    "unit": "set",
                    "unit_price": str(material_cost),
                }
            ],
            send_immediately=True,
            valid_until=timezone.now() + timedelta(hours=48),
        )
        if q.status != "PENDING":
            quotation_services.support_send_estimate_to_customer(quotation=q, support_user=support)
        quotation_services.approve_quotation(quotation=q, actor_user=customer, approval_channel="APP")
        booking_services.start_work(booking=booking, technician_user=tech.user)
        # Seeded dev walkthrough booking attaches synthetic completion marker without local image binary
        booking.status = BookingStatus.WORK_SUBMITTED
        booking.technician_completed_at = timezone.now()
        booking.save(update_fields=["status", "technician_completed_at", "updated_at"])
        BookingActivityLog.objects.create(
            booking=booking,
            actor=tech.user,
            action="WORK_SUBMITTED",
            from_status=BookingStatus.IN_PROGRESS,
            to_status=BookingStatus.WORK_SUBMITTED,
            note="Demo work submitted for customer review.",
        )
        return booking
