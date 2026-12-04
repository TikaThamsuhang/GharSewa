"""API views for customer profile and private service address management."""
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.views import APIView

from common.permissions import IsCustomer
from common.responses import success_response
from . import services
from .models import Address
from .serializers import AddressSerializer, CustomerProfileSerializer


class CustomerProfileView(APIView):
    """Retrieve or update the authenticated customer's profile preferences."""

    permission_classes = [IsCustomer]

    @extend_schema(responses={200: CustomerProfileSerializer}, tags=["Customers"])
    def get(self, request):
        profile = services.get_or_create_customer_profile(request.user)
        return success_response(data=CustomerProfileSerializer(profile).data)

    @extend_schema(request=CustomerProfileSerializer, responses={200: CustomerProfileSerializer}, tags=["Customers"])
    def patch(self, request):
        profile = services.get_or_create_customer_profile(request.user)
        serializer = CustomerProfileSerializer(profile, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return success_response(data=CustomerProfileSerializer(profile).data)


class AddressListCreateView(APIView):
    """List or create private service addresses for the authenticated customer."""

    permission_classes = [IsCustomer]

    @extend_schema(responses={200: AddressSerializer(many=True)}, tags=["Customers"])
    def get(self, request):
        addresses = Address.objects.filter(user=request.user, is_active=True)
        return success_response(data=AddressSerializer(addresses, many=True).data)

    @extend_schema(request=AddressSerializer, responses={201: AddressSerializer}, tags=["Customers"])
    def post(self, request):
        serializer = AddressSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        address = services.create_address(user=request.user, **serializer.validated_data)
        return success_response(
            data=AddressSerializer(address).data,
            status_code=status.HTTP_201_CREATED,
        )


class AddressDetailView(APIView):
    """Retrieve, update, or soft-delete one of the authenticated customer's addresses."""

    permission_classes = [IsCustomer]

    def _get_address(self, request, pk):
        return get_object_or_404(Address, pk=pk, user=request.user, is_active=True)

    @extend_schema(responses={200: AddressSerializer}, tags=["Customers"])
    def get(self, request, pk):
        address = self._get_address(request, pk)
        return success_response(data=AddressSerializer(address).data)

    @extend_schema(request=AddressSerializer, responses={200: AddressSerializer}, tags=["Customers"])
    def patch(self, request, pk):
        address = self._get_address(request, pk)
        serializer = AddressSerializer(address, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        updated = services.update_address(address=address, **serializer.validated_data)
        return success_response(data=AddressSerializer(updated).data)

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Customers"])
    def delete(self, request, pk):
        address = self._get_address(request, pk)
        services.soft_delete_address(address=address)
        return success_response(data={"message": "Address deleted successfully."})
