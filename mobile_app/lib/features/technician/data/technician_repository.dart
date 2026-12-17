import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';
import '../../customer/models/customer_models.dart';
import '../models/technician_models.dart';

class TechnicianRepository {
  TechnicianRepository(this._client);

  final ApiClient _client;

  Future<TechnicianOwnProfileModel> fetchOwnProfile() async {
    try {
      final resp = await _client.dio.get(ApiConstants.technicianProfile);
      return TechnicianOwnProfileModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TechnicianOwnProfileModel> updateOwnProfile({
    String? bio,
    int? yearsExperience,
    bool? isAvailable,
  }) async {
    try {
      final resp = await _client.dio.patch(
        ApiConstants.technicianProfile,
        data: {
          'bio': ?bio,
          'years_experience': ?yearsExperience,
          'is_available': ?isAvailable,
        },
      );
      return TechnicianOwnProfileModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TechnicianOwnProfileModel> submitVerificationDocument({
    required Uint8List bytes,
    required String fileName,
    required String idDocumentType,
    String idDocumentNumber = '',
  }) async {
    try {
      final formData = FormData.fromMap({
        'id_document': MultipartFile.fromBytes(bytes, filename: fileName),
        'id_document_type': idDocumentType,
        'id_document_number': idDocumentNumber,
      });
      final resp = await _client.dio.post(
        '/technicians/verification/',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      return TechnicianOwnProfileModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<VerificationLogModel>> fetchVerificationLogs() async {
    try {
      final resp = await _client.dio.get('/technicians/verification/logs/');
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => VerificationLogModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<ServiceCatalogItemModel>> fetchAllActiveServices() async {
    try {
      final resp = await _client.dio.get(ApiConstants.services, queryParameters: {'page_size': 100});
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => ServiceCatalogItemModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> addServiceOffering({
    required String serviceId,
    String description = '',
    String? minPrice,
    String? maxPrice,
  }) async {
    try {
      await _client.dio.post(
        '/technicians/services/',
        data: {
          'service_id': serviceId,
          'description': description,
          if (minPrice != null && minPrice.isNotEmpty) 'min_price': minPrice,
          if (maxPrice != null && maxPrice.isNotEmpty) 'max_price': maxPrice,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> updateServiceOffering(
    String id, {
    String? description,
    String? minPrice,
    String? maxPrice,
    bool? isActive,
  }) async {
    try {
      await _client.dio.patch(
        '/technicians/services/$id/',
        data: {
          'description': ?description,
          if (minPrice != null) 'min_price': minPrice.trim().isEmpty ? null : minPrice.trim(),
          if (maxPrice != null) 'max_price': maxPrice.trim().isEmpty ? null : maxPrice.trim(),
          'is_active': ?isActive,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deleteServiceOffering(String id) async {
    try {
      await _client.dio.delete('/technicians/services/$id/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> addServiceArea({
    required String city,
    required String district,
    int? wardNumber,
  }) async {
    try {
      await _client.dio.post(
        '/technicians/areas/',
        data: {
          'city': city,
          'district': district,
          'ward_number': ?wardNumber,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deleteServiceArea(String id) async {
    try {
      await _client.dio.delete('/technicians/areas/$id/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<BookingModel>> fetchBookings() async {
    try {
      final resp = await _client.dio.get(ApiConstants.bookings);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => BookingModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> acceptBooking(String bookingId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/accept/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> rejectBooking(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/reject/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> scheduleInspection(String bookingId, DateTime scheduledAt, String note) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/schedule-inspection/',
        data: {
          'inspection_scheduled_at': scheduledAt.toUtc().toIso8601String(),
          'note': note,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> completeInspection(String bookingId, String notes) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/complete-inspection/',
        data: {'inspection_notes': notes},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> proposeDirectAgreement(
    String bookingId, {
    required String agreedPrice,
    required String description,
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/direct-agreement/propose/',
        data: {
          'agreed_price': agreedPrice,
          'agreement_description': description,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> submitQuotation(
    String bookingId, {
    required String labourCost,
    required String materialCost,
    required String additionalCost,
    String additionalChargeDescription = '',
    List<QuotationItemModel> items = const [],
    String description = '',
    required DateTime validUntil,
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/quotations/',
        data: {
          'labour_cost': labourCost,
          'material_cost': materialCost,
          'additional_cost': additionalCost,
          if (additionalChargeDescription.trim().isNotEmpty)
            'additional_charge_description': additionalChargeDescription.trim(),
          if (items.isNotEmpty) 'items': items.map((e) => e.toJson()).toList(),
          'description': description.trim(),
          'valid_until': validUntil.toUtc().toIso8601String(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> startWork(String bookingId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/start/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> completeWork(String bookingId) async {
    try {
      await _client.dio.post('${ApiConstants.bookings}$bookingId/complete/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> uploadJobPhoto(
    String bookingId, {
    required Uint8List bytes,
    required String fileName,
    required String attachmentType,
    String description = '',
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
        'attachment_type': attachmentType,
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

  Future<List<PaymentRecordModel>> fetchEarnings() async {
    try {
      final resp = await _client.dio.get(ApiConstants.payments);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => PaymentRecordModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<TechnicianScheduleModel>> fetchSchedules() async {
    try {
      final resp = await _client.dio.get(ApiConstants.technicianSchedules);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => TechnicianScheduleModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TechnicianScheduleModel> saveSchedule({
    required int dayOfWeek,
    required bool isWorking,
    String startTime = '09:00:00',
    String endTime = '18:00:00',
  }) async {
    try {
      final resp = await _client.dio.post(
        ApiConstants.technicianSchedules,
        data: {
          'day_of_week': dayOfWeek,
          'is_working': isWorking,
          'start_time': startTime,
          'end_time': endTime,
        },
      );
      return TechnicianScheduleModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<TechnicianUnavailablePeriodModel>> fetchUnavailablePeriods() async {
    try {
      final resp = await _client.dio.get(ApiConstants.technicianUnavailablePeriods);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => TechnicianUnavailablePeriodModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> createUnavailablePeriod({
    required DateTime startDatetime,
    required DateTime endDatetime,
    String reason = '',
  }) async {
    try {
      await _client.dio.post(
        ApiConstants.technicianUnavailablePeriods,
        data: {
          'start_datetime': startDatetime.toUtc().toIso8601String(),
          'end_datetime': endDatetime.toUtc().toIso8601String(),
          'reason': reason.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deleteUnavailablePeriod(String id) async {
    try {
      await _client.dio.delete('${ApiConstants.technicianUnavailablePeriods}$id/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<TechnicianPayoutMethodModel>> fetchPayoutMethods() async {
    try {
      final resp = await _client.dio.get(ApiConstants.technicianPayoutMethods);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => TechnicianPayoutMethodModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TechnicianPayoutMethodModel> savePayoutMethod({
    required String methodType,
    required String accountHolderName,
    String bankName = '',
    String branchName = '',
    String accountNumber = '',
    String walletNumber = '',
    bool isDefault = true,
  }) async {
    try {
      final resp = await _client.dio.post(
        ApiConstants.technicianPayoutMethods,
        data: {
          'method_type': methodType,
          'account_holder_name': accountHolderName.trim(),
          'bank_name': bankName.trim(),
          'branch_name': branchName.trim(),
          'account_number': accountNumber.trim(),
          'wallet_number': walletNumber.trim(),
          'is_default': isDefault,
        },
      );
      return TechnicianPayoutMethodModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TechnicianEarningsBundle> fetchManagedEarnings() async {
    try {
      final resp = await _client.dio.get(ApiConstants.technicianEarnings);
      return TechnicianEarningsBundle.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<TechnicianPayoutModel>> fetchManagedPayouts() async {
    try {
      final resp = await _client.dio.get(ApiConstants.technicianPayouts);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => TechnicianPayoutModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final technicianRepositoryProvider = Provider<TechnicianRepository>((ref) {
  return TechnicianRepository(ref.watch(apiClientProvider));
});
