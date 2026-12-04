"""Signals to auto-create TechnicianProfile when a TECHNICIAN user is created."""
from django.db.models.signals import post_save
from django.dispatch import receiver

from apps.accounts.models import User, UserRole
from .models import TechnicianProfile


@receiver(post_save, sender=User)
def create_technician_profile(sender, instance: User, created: bool, **kwargs):
    if created and instance.role == UserRole.TECHNICIAN:
        TechnicianProfile.objects.get_or_create(user=instance)
