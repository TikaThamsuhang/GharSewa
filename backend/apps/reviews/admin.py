"""Django Admin registration for Review moderation."""
from django.contrib import admin

from .models import Review
from .services import recalculate_technician_rating


@admin.register(Review)
class ReviewAdmin(admin.ModelAdmin):
    list_display = ("booking", "technician", "customer", "rating", "is_visible", "created_at")
    list_filter = ("rating", "is_visible")
    search_fields = ("customer__phone_number", "technician__user__phone_number", "comment")
    readonly_fields = ("id", "booking", "customer", "technician", "created_at", "updated_at")

    def save_model(self, request, obj, form, change):
        super().save_model(request, obj, form, change)
        if change and "is_visible" in form.changed_data:
            recalculate_technician_rating(obj.technician)
