"""Business logic for in-app notifications and FCM device token registration."""
import logging

from django.utils import timezone

from .models import DeviceToken, Notification, NotificationType

logger = logging.getLogger(__name__)


def register_device_token(*, user, fcm_token: str, platform: str) -> DeviceToken:
    """Register or reassign an FCM token to the currently authenticated user."""
    cleaned_token = fcm_token.strip()
    token_obj, _ = DeviceToken.objects.update_or_create(
        fcm_token=cleaned_token,
        defaults={
            "user": user,
            "platform": platform,
            "is_active": True,
        },
    )
    return token_obj


def create_notification(
    *,
    user,
    title: str,
    body: str,
    notification_type: str = NotificationType.GENERAL,
    reference_id=None,
    reference_type: str = "",
) -> Notification:
    """Persist an in-app notification and dispatch push notification hook."""
    notification = Notification.objects.create(
        user=user,
        title=title[:150],
        body=body,
        notification_type=notification_type,
        reference_id=reference_id,
        reference_type=reference_type,
    )
    _send_push_to_user_devices(user=user, notification=notification)
    return notification


def _send_push_to_user_devices(*, user, notification: Notification) -> None:
    """Push notification dispatch hook (logs active tokens until FCM credentials are configured)."""
    tokens = list(
        DeviceToken.objects.filter(user=user, is_active=True).values_list("fcm_token", flat=True)
    )
    if tokens:
        logger.info(
            "[GHARSEWA PUSH] user=%s type=%s tokens=%d title=%s",
            user.id,
            notification.notification_type,
            len(tokens),
            notification.title,
        )


def mark_notification_read(*, notification: Notification) -> Notification:
    if not notification.is_read:
        notification.is_read = True
        notification.read_at = timezone.now()
        notification.save(update_fields=["is_read", "read_at", "updated_at"])
    return notification


def mark_all_notifications_read(*, user) -> int:
    return Notification.objects.filter(user=user, is_read=False).update(
        is_read=True,
        read_at=timezone.now(),
    )


def notify_support_staff(
    *,
    title: str,
    body: str,
    notification_type: str = NotificationType.SUPPORT_ALERT,
    reference_id=None,
    reference_type: str = "BOOKING",
    assigned_support=None,
) -> list[Notification]:
    """Notify the assigned Support officer or all active Customer Support users."""
    from apps.accounts.models import User, UserRole

    if assigned_support is not None and assigned_support.is_active:
        recipients = [assigned_support]
    else:
        recipients = list(
            User.objects.filter(role=UserRole.CUSTOMER_SUPPORT, is_active=True)
        )

    created = []
    for recipient in recipients:
        created.append(
            create_notification(
                user=recipient,
                title=title,
                body=body,
                notification_type=notification_type,
                reference_id=reference_id,
                reference_type=reference_type,
            )
        )
    return created
