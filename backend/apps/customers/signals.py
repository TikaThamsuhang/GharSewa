"""Signals to auto-create CustomerProfile when a CUSTOMER user is created."""
from django.db.models.signals import post_save
from django.dispatch import receiver

from apps.accounts.models import User, UserRole
from .models import CustomerProfile


@receiver(post_save, sender=User)
def create_customer_profile(sender, instance: User, created: bool, **kwargs):
    if created and instance.role == UserRole.CUSTOMER:
        CustomerProfile.objects.get_or_create(user=instance)
