"""Provider-independent online payment architecture for GHARSEWA."""
from __future__ import annotations

import hashlib
import hmac
import uuid
from dataclasses import dataclass
from decimal import Decimal
from typing import Protocol

from django.conf import settings
from rest_framework import status

from common.exceptions import ServiceError


@dataclass(frozen=True)
class InitiationResult:
    payment_method: str
    transaction_reference: str
    is_demo: bool
    provider_payload: dict


@dataclass(frozen=True)
class VerificationResult:
    verified: bool
    payment_status: str  # PAID, FAILED, CANCELLED
    provider_reference: str
    failure_reason: str
    metadata: dict


class PaymentProvider(Protocol):
    """Contract implemented by DemoPaymentProvider and future real Nepal gateways."""

    method: str
    is_demo: bool

    def initiate(self, *, booking_id: str, customer_id: str, amount: Decimal, currency: str) -> InitiationResult: ...

    def verify(
        self,
        *,
        booking_id: str,
        customer_id: str,
        expected_amount: Decimal,
        expected_currency: str,
        transaction_reference: str,
        stored_payload: dict,
        outcome: str,
        failure_reason: str = "",
    ) -> VerificationResult: ...


def _sign_challenge(*, booking_id: str, customer_id: str, amount: Decimal, currency: str, reference: str) -> str:
    msg = f"{booking_id}:{customer_id}:{amount:.2f}:{currency}:{reference}".encode("utf-8")
    key = settings.SECRET_KEY.encode("utf-8")
    return hmac.new(key, msg, hashlib.sha256).hexdigest()


class DemoPaymentProvider:
    """
    Simulated online payment provider strictly restricted to development/demo environments.

    Supports simulated customer selections (DEMO, ESEWA, KHALTI, BANK_TRANSFER)
    with server-issued references and HMAC verification signatures so no client
    payload alone can forge or confirm a paid booking.
    """

    def __init__(self, method: str = "DEMO") -> None:
        self.method = (method or "DEMO").strip().upper()
        self.is_demo = True

    def _ensure_demo_enabled(self) -> None:
        if not getattr(settings, "ENABLE_DEMO_PAYMENTS", False):
            if self.method in {"ESEWA", "KHALTI", "BANK_TRANSFER"}:
                raise ServiceError(
                    code="GATEWAY_NOT_CONFIGURED",
                    message=f"{self.method.replace('_', ' ').title()} live merchant credentials are not configured.",
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                )
            raise ServiceError(
                code="DEMO_PAYMENT_DISABLED",
                message="Demo payments are disabled in production environments.",
                status_code=status.HTTP_403_FORBIDDEN,
            )

    def initiate(self, *, booking_id: str, customer_id: str, amount: Decimal, currency: str) -> InitiationResult:
        self._ensure_demo_enabled()
        prefix = "DEMO" if self.method == "DEMO" else f"DEMO-{self.method}"
        reference = f"{prefix}-{uuid.uuid4().hex[:10].upper()}"
        digest = _sign_challenge(
            booking_id=str(booking_id),
            customer_id=str(customer_id),
            amount=amount,
            currency=currency,
            reference=reference,
        )
        return InitiationResult(
            payment_method=self.method,
            transaction_reference=reference,
            is_demo=True,
            provider_payload={
                "provider": "DEMO",
                "selected_channel": self.method,
                "challenge_hmac": digest,
            },
        )

    def verify(
        self,
        *,
        booking_id: str,
        customer_id: str,
        expected_amount: Decimal,
        expected_currency: str,
        transaction_reference: str,
        stored_payload: dict,
        outcome: str,
        failure_reason: str = "",
    ) -> VerificationResult:
        self._ensure_demo_enabled()

        expected_digest = _sign_challenge(
            booking_id=str(booking_id),
            customer_id=str(customer_id),
            amount=expected_amount,
            currency=expected_currency,
            reference=transaction_reference,
        )
        stored_digest = str((stored_payload or {}).get("challenge_hmac", ""))
        if not stored_digest or not hmac.compare_digest(stored_digest, expected_digest):
            raise ServiceError(
                code="PAYMENT_VERIFICATION_FAILED",
                message="Transaction signature could not be verified on the server.",
                status_code=status.HTTP_400_BAD_REQUEST,
            )

        normalized = (outcome or "SUCCESS").strip().upper()
        if normalized == "FAILED":
            return VerificationResult(
                verified=False,
                payment_status="FAILED",
                provider_reference="",
                failure_reason=failure_reason.strip() or "Demo payment failed.",
                metadata={"provider": "DEMO", "outcome": "FAILED"},
            )
        if normalized == "CANCELLED":
            return VerificationResult(
                verified=False,
                payment_status="CANCELLED",
                provider_reference="",
                failure_reason=failure_reason.strip() or "Customer cancelled the demo payment.",
                metadata={"provider": "DEMO", "outcome": "CANCELLED"},
            )
        if normalized != "SUCCESS":
            raise ServiceError(
                code="INVALID_PAYMENT_OUTCOME",
                message="Unsupported demo payment outcome.",
                field="outcome",
            )

        return VerificationResult(
            verified=True,
            payment_status="PAID",
            provider_reference=f"VERIFIED-{transaction_reference}",
            failure_reason="",
            metadata={"provider": "DEMO", "outcome": "SUCCESS"},
        )


def get_payment_provider(payment_method: str) -> PaymentProvider:
    """Resolve an active payment provider by method code."""
    method = (payment_method or "").strip().upper()
    if method in {"DEMO", "ESEWA", "KHALTI", "BANK_TRANSFER"}:
        return DemoPaymentProvider(method=method)
    raise ServiceError(
        code="UNSUPPORTED_PAYMENT_METHOD",
        message=f"Unsupported payment method '{payment_method}'.",
        field="payment_method",
    )
