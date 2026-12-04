"""API views for user registration, phone OTP verification, JWT auth, and account management."""
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.views import APIView
from rest_framework_simplejwt.views import TokenRefreshView as SimpleJWTTokenRefreshView

from common.responses import success_response
from . import services
from .serializers import (
    ChangePasswordSerializer,
    LoginSerializer,
    LogoutSerializer,
    RegisterSerializer,
    ResendOTPSerializer,
    UserSerializer,
    UserUpdateSerializer,
    VerifyPhoneSerializer,
)


class RegisterView(APIView):
    """Register a new customer or technician account and issue a phone OTP."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(request=RegisterSerializer, responses={201: UserSerializer}, tags=["Auth"])
    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        user = services.register_user(**serializer.validated_data)
        return success_response(
            data={
                "user": UserSerializer(user).data,
                "message": "Registration successful. Please verify your phone number with the OTP sent.",
            },
            status_code=status.HTTP_201_CREATED,
        )


class VerifyPhoneView(APIView):
    """Verify phone number with 6-digit OTP and return JWT tokens."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(request=VerifyPhoneSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Auth"])
    def post(self, request):
        serializer = VerifyPhoneSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        result = services.verify_phone_otp(
            phone_number=serializer.validated_data["phone_number"],
            code=serializer.validated_data["otp"],
        )
        return success_response(
            data={
                "user": UserSerializer(result["user"]).data,
                "tokens": result["tokens"],
            }
        )


class ResendOTPView(APIView):
    """Resend a fresh phone verification OTP (cooldown enforced)."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(request=ResendOTPSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Auth"])
    def post(self, request):
        serializer = ResendOTPSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        services.resend_verification_otp(
            phone_number=serializer.validated_data["phone_number"],
        )
        return success_response(
            data={"message": "A new verification code has been sent."}
        )


class LoginView(APIView):
    """Authenticate with Nepalese phone number and password."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(request=LoginSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Auth"])
    def post(self, request):
        serializer = LoginSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        result = services.authenticate_user(**serializer.validated_data)
        return success_response(
            data={
                "user": UserSerializer(result["user"]).data,
                "tokens": result["tokens"],
            }
        )


class TokenRefreshView(SimpleJWTTokenRefreshView):
    """Exchange a valid refresh token for a new access (and rotated refresh) token."""

    @extend_schema(tags=["Auth"])
    def post(self, request, *args, **kwargs):
        response = super().post(request, *args, **kwargs)
        return success_response(data=response.data, status_code=response.status_code)


class LogoutView(APIView):
    """Invalidate a refresh token by adding it to the blacklist."""

    permission_classes = [IsAuthenticated]

    @extend_schema(request=LogoutSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Auth"])
    def post(self, request):
        serializer = LogoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        services.logout_user(refresh_token=serializer.validated_data["refresh"])
        return success_response(data={"message": "Logged out successfully."})


class MeView(APIView):
    """Retrieve or update the currently authenticated user's basic account details."""

    permission_classes = [IsAuthenticated]
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    @extend_schema(responses={200: UserSerializer}, tags=["Auth"])
    def get(self, request):
        return success_response(data=UserSerializer(request.user, context={"request": request}).data)

    @extend_schema(request=UserUpdateSerializer, responses={200: UserSerializer}, tags=["Auth"])
    def patch(self, request):
        serializer = UserUpdateSerializer(request.user, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return success_response(data=UserSerializer(request.user, context={"request": request}).data)


class ChangePasswordView(APIView):
    """Change the authenticated user's password."""

    permission_classes = [IsAuthenticated]

    @extend_schema(request=ChangePasswordSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Auth"])
    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        services.change_user_password(
            user=request.user,
            old_password=serializer.validated_data["old_password"],
            new_password=serializer.validated_data["new_password"],
        )
        return success_response(data={"message": "Password updated successfully."})
