import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';
import '../models/customer_models.dart';

class CustomerRepository {
  CustomerRepository(this._client);

  final ApiClient _client;

  Future<PlatformConfigModel> fetchPlatformConfig() async {
    try {
      final resp = await _client.dio.get(ApiConstants.platformConfig);
      return PlatformConfigModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<ServiceAvailabilityModel> fetchServiceAvailability(
    String serviceId, {
    String? city,
    String? district,
    int? wardNumber,
  }) async {
    try {
      final resp = await _client.dio.get(
        '${ApiConstants.services}$serviceId/availability/',
        queryParameters: {
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          if (district != null && district.trim().isNotEmpty)
            'district': district.trim(),
          'ward_number': ?wardNumber,
        },
      );
      return ServiceAvailabilityModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<ServiceCategoryModel>> fetchCategories() async {
    try {
      final resp = await _client.dio.get(ApiConstants.serviceCategories);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => ServiceCategoryModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<ServiceItemModel>> fetchServices({
    String? categorySlug,
    String? search,
  }) async {
    try {
      final resp = await _client.dio.get(
        ApiConstants.services,
        queryParameters: {
          if (categorySlug != null && categorySlug.isNotEmpty) 'category': categorySlug,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => ServiceItemModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<PublicTechnicianModel>> fetchVerifiedTechnicians({
    String? categorySlug,
    String? serviceId,
    String? search,
    bool availableOnly = false,
  }) async {
    try {
      final resp = await _client.dio.get(
        ApiConstants.technicians,
        queryParameters: {
          if (categorySlug != null && categorySlug.isNotEmpty) 'category': categorySlug,
          if (serviceId != null && serviceId.isNotEmpty) 'service': serviceId,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (availableOnly) 'is_available': 'true',
        },
      );
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => PublicTechnicianModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PublicTechnicianModel> fetchTechnicianPublicDetail(String technicianId) async {
    try {
      final resp = await _client.dio.get('${ApiConstants.technicians}$technicianId/public/');
      final raw = _client.unwrapData<Map<String, dynamic>>(resp);
      return PublicTechnicianModel.fromJson(raw);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<ReviewModel>> fetchTechnicianReviews(String technicianId) async {
    try {
      final resp = await _client.dio.get('${ApiConstants.technicians}$technicianId/reviews/');
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => ReviewModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<AddressModel>> fetchAddresses() async {
    try {
      final resp = await _client.dio.get(ApiConstants.customerAddresses);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => AddressModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<AddressModel> createAddress({
    required String label,
    required String streetAddress,
    int? wardNumber,
    String city = 'Ghorahi',
    String district = 'Dang',
    bool isDefault = false,
  }) async {
    try {
      final resp = await _client.dio.post(
        ApiConstants.customerAddresses,
        data: {
          'label': label,
          'street_address': streetAddress,
          'ward_number': ?wardNumber,
          'city': city,
          'district': district,
          'is_default': isDefault,
        },
      );
      return AddressModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deleteAddress(String id) async {
    try {
      await _client.dio.delete('${ApiConstants.customerAddresses}$id/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<BookingModel>> fetchBookings({String? statusFilter}) async {
    try {
      final resp = await _client.dio.get(
        ApiConstants.bookings,
        queryParameters: {
          if (statusFilter != null && statusFilter.isNotEmpty) 'status': statusFilter,
        },
      );
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => BookingModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<BookingModel> createBooking({
    String? technicianId,
    required String serviceId,
    required String addressId,
    required String bookingType,
    String problemName = '',
    String description = '',
    String customerNotes = '',
    String locationLandmark = '',
    String urgency = 'NORMAL',
    DateTime? preferredDatetime,
    double? serviceLatitude,
    double? serviceLongitude,
  }) async {
    try {
      final resp = await _client.dio.post(
        ApiConstants.bookings,
        data: {
          if (technicianId != null && technicianId.trim().isNotEmpty)
            'technician_id': technicianId.trim(),
          'service_id': serviceId,
          'address_id': addressId,
          'booking_type': bookingType,
          'problem_name': problemName,
          'description': description,
          'customer_notes': customerNotes,
          if (locationLandmark.trim().isNotEmpty)
            'location_landmark': locationLandmark.trim(),
          'urgency': urgency,
          if (preferredDatetime != null)
            'preferred_datetime': preferredDatetime.toUtc().toIso8601String(),
          if (serviceLatitude != null)
            'service_latitude': serviceLatitude.toStringAsFixed(6),
          if (serviceLongitude != null)
            'service_longitude': serviceLongitude.toStringAsFixed(6),
        },
      );
      return BookingModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> approveInspectionFee(String bookingId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/approve-inspection-fee/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> rejectWork(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/reject-work/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> uploadCustomerProblemPhoto(
    String bookingId, {
    required Uint8List bytes,
    required String fileName,
    String description = '',
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
        'attachment_type': 'CUSTOMER_PHOTO',
        'description': description,
      });
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/attachments/',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<BookingModel> fetchBookingDetail(String bookingId) async {
    try {
      final resp = await _client.dio.get('${ApiConstants.bookings}$bookingId/');
      return BookingModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<BookingActivityLogModel>> fetchBookingHistory(String bookingId) async {
    try {
      final resp = await _client.dio.get('${ApiConstants.bookings}$bookingId/history/');
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => BookingActivityLogModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<QuotationModel>> fetchQuotations(String bookingId) async {
    try {
      final resp = await _client.dio.get('${ApiConstants.bookings}$bookingId/quotations/');
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => QuotationModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> approveQuotation(String bookingId, String quotationId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/quotations/$quotationId/approve/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> rejectQuotation(String bookingId, String quotationId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/quotations/$quotationId/reject/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> approveDirectAgreement(String bookingId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/direct-agreement/approve/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> confirmCompletion(String bookingId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/confirm-completion/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PaymentConfigModel> fetchPaymentConfig() async {
    try {
      final resp = await _client.dio.get(ApiConstants.paymentsConfig);
      return PaymentConfigModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PaymentSummaryModel?> fetchBookingPayment(String bookingId) async {
    try {
      final resp = await _client.dio.get('${ApiConstants.bookings}$bookingId/payment/');
      return PaymentSummaryModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw ApiException.fromDioException(e);
    }
  }

  Future<PaymentSummaryModel> initiateOnlinePayment(
    String bookingId, {
    String paymentMethod = 'DEMO',
    String? idempotencyKey,
  }) async {
    try {
      final resp = await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/payment/initiate/',
        data: {
          'payment_method': paymentMethod,
          if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            'idempotency_key': idempotencyKey.trim(),
        },
      );
      return PaymentSummaryModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<OnlinePaymentVerificationResult> verifyOnlinePayment(
    String bookingId, {
    String paymentMethod = 'DEMO',
    required String transactionReference,
    String outcome = 'SUCCESS',
    String? amount,
    String currency = 'NPR',
    String failureReason = '',
    String? idempotencyKey,
  }) async {
    try {
      final resp = await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/payment/verify/',
        data: {
          'payment_method': paymentMethod,
          'transaction_reference': transactionReference,
          'outcome': outcome,
          if (amount != null && amount.trim().isNotEmpty) 'amount': amount.trim(),
          'currency': currency,
          if (failureReason.trim().isNotEmpty) 'failure_reason': failureReason.trim(),
          if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            'idempotency_key': idempotencyKey.trim(),
        },
      );
      return OnlinePaymentVerificationResult.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> cancelBooking(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/cancel/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> disputeBooking(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/dispute/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> submitReview(String bookingId, int rating, String comment) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/review/',
        data: {'rating': rating, 'comment': comment},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> submitComplaint(String bookingId, String subject, String description) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/complaint/',
        data: {'subject': subject, 'description': description},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<NotificationModel>> fetchNotifications() async {
    try {
      final resp = await _client.dio.get(ApiConstants.notifications);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => NotificationModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await _client.dio.post('${ApiConstants.notifications}$id/read/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _client.dio.post('${ApiConstants.notifications}read-all/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  return CustomerRepository(ref.watch(apiClientProvider));
});

final platformConfigProvider = FutureProvider<PlatformConfigModel>((ref) {
  return ref.watch(customerRepositoryProvider).fetchPlatformConfig();
});

final serviceAvailabilityProvider = FutureProvider.autoDispose
    .family<ServiceAvailabilityModel, String>((ref, serviceId) {
  return ref.watch(customerRepositoryProvider).fetchServiceAvailability(serviceId);
});
