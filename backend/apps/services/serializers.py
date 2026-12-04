"""Serializers for public service category and service endpoints."""
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from .models import Service, ServiceCategory


class ServiceSerializer(serializers.ModelSerializer):
    category_id = serializers.UUIDField(source="category.id", read_only=True)
    category_name = serializers.CharField(source="category.name", read_only=True)
    category_slug = serializers.CharField(source="category.slug", read_only=True)

    class Meta:
        model = Service
        fields = (
            "id",
            "category_id",
            "category_name",
            "category_slug",
            "name",
            "slug",
            "description",
        )


class ServiceCategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = ServiceCategory
        fields = (
            "id",
            "name",
            "slug",
            "description",
            "icon",
            "display_order",
        )


class ServiceCategoryDetailSerializer(ServiceCategorySerializer):
    services = serializers.SerializerMethodField()

    class Meta(ServiceCategorySerializer.Meta):
        fields = ServiceCategorySerializer.Meta.fields + ("services",)

    @extend_schema_field(ServiceSerializer(many=True))
    def get_services(self, obj):
        active_services = obj.services.filter(is_active=True)
        return ServiceSerializer(active_services, many=True).data
