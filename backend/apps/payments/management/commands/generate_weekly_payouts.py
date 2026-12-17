"""Django management command to generate Monday weekly payout batches (Mon-Sun Nepal period)."""
from datetime import date

from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand

from apps.accounts.models import UserRole
from apps.payments.services import generate_weekly_payouts

User = get_user_model()


class Command(BaseCommand):
    help = "Generate idempotent weekly technician payout batches for closed Mon-Sun Nepal periods."

    def add_arguments(self, parser):
        parser.add_argument(
            "--period-end-date",
            type=str,
            default=None,
            help="Optional ISO YYYY-MM-DD end date (defaults to most recent completed Sunday).",
        )
        parser.add_argument(
            "--include-current-week",
            action="store_true",
            help="Include earnings from the current in-progress Mon-Sun week.",
        )

    def handle(self, *args, **options):
        admin_user = (
            User.objects.filter(role=UserRole.ADMIN, is_active=True)
            .order_by("created_at")
            .first()
        )
        if not admin_user:
            self.stderr.write("No active ADMIN user found to record payout generation.")
            return

        period_end = (
            date.fromisoformat(options["period_end_date"])
            if options.get("period_end_date")
            else None
        )
        payouts = generate_weekly_payouts(
            admin_user=admin_user,
            period_end_date=period_end,
            include_current_week=bool(options.get("include_current_week")),
        )
        self.stdout.write(
            self.style.SUCCESS(f"Generated {len(payouts)} weekly technician payout batch(es).")
        )
