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

  /// Resolves relative Django `/media/...` paths and rewrites local loopback hosts
  /// (`127.0.0.1` / `localhost`) to match the active server origin (e.g. `10.0.2.2`).
  static String? resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    final baseUri = Uri.parse(baseUrl);
    final origin = '${baseUri.scheme}://${baseUri.host}${baseUri.hasPort ? ':${baseUri.port}' : ''}';

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final parsed = Uri.tryParse(trimmed);
      if (parsed != null &&
          (parsed.host == '127.0.0.1' ||
              parsed.host == 'localhost' ||
              parsed.host == '10.0.2.2') &&
          parsed.host != baseUri.host) {
        return parsed
            .replace(
              scheme: baseUri.scheme,
              host: baseUri.host,
              port: baseUri.hasPort ? baseUri.port : null,
            )
            .toString();
      }
      return trimmed;
    }

    final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$origin$path';
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);

  // System
  static const String health = '/health/';
  static const String platformConfig = '/config/';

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
  static const String technicianSchedules = '/technicians/schedules/';
  static const String technicianUnavailablePeriods = '/technicians/unavailable-periods/';

  // Bookings, Payments & Notifications
  static const String bookings = '/bookings/';
  static const String supportDashboard = '/bookings/support-dashboard/';
  static const String supportCreateBooking = '/bookings/support-create/';
  static const String complaints = '/complaints/';
  static const String payments = '/payments/';
  static const String paymentsConfig = '/payments/config/';
  static const String technicianPayoutMethods = '/payments/technician/payout-methods/';
  static const String technicianEarnings = '/payments/technician/earnings/';
  static const String technicianPayouts = '/payments/technician/payouts/';
  static const String adminFinancialSummary = '/payments/admin/financial-summary/';
  static const String adminPayouts = '/payments/admin/payouts/';
  static const String adminBase = '/admin/';
  static const String notifications = '/notifications/';
}
