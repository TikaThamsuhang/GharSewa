import 'package:flutter/foundation.dart';

/// API configuration and endpoint paths for the GHARSEWA backend.
class ApiConstants {
  ApiConstants._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Uses `--dart-define=API_BASE_URL=...` when provided; otherwise defaults to
  /// `10.0.2.2` on Android emulators and `127.0.0.1` on Web/iOS/Desktop.
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://127.0.0.1:8000/api/v1';
  }

  /// Resolves relative Django `/media/...` paths into full URLs using the active server origin.
  static String? resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final uri = Uri.parse(baseUrl);
    final origin = '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
    final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$origin$path';
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);

  // System
  static const String health = '/health/';

  // Authentication
  static const String register = '/auth/register/';
  static const String verifyPhone = '/auth/verify-phone/';
  static const String resendOtp = '/auth/resend-otp/';
  static const String login = '/auth/login/';
  static const String tokenRefresh = '/auth/token/refresh/';
  static const String logout = '/auth/logout/';
  static const String me = '/auth/me/';
  static const String changePassword = '/auth/password/change/';
  static const String deviceToken = '/auth/device-token/';

  // Services
  static const String serviceCategories = '/services/categories/';
  static const String services = '/services/';

  // Customers & Technicians
  static const String customerProfile = '/customers/profile/';
  static const String customerAddresses = '/customers/addresses/';
  static const String technicians = '/technicians/';
  static const String technicianProfile = '/technicians/profile/';

  // Bookings & Notifications
  static const String bookings = '/bookings/';
  static const String complaints = '/complaints/';
  static const String payments = '/payments/';
  static const String notifications = '/notifications/';
}
