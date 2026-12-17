import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';
import '../../customer/models/customer_models.dart';
import '../../technician/models/technician_models.dart';

class SupportDashboardCounts {
  const SupportDashboardCounts({
    this.requested = 0,
    this.technicianAssigned = 0,
    this.technicianDeclined = 0,
    this.estimateReceived = 0,
    this.awaitingCustomerApproval = 0,
    this.inProgress = 0,
    this.workSubmitted = 0,
    this.awaitingPayment = 0,
    this.onHold = 0,
    this.disputed = 0,
    this.completed = 0,
    this.openComplaints = 0,
  });

  final int requested;
  final int technicianAssigned;
  final int technicianDeclined;
  final int estimateReceived;
  final int awaitingCustomerApproval;
  final int inProgress;
  final int workSubmitted;
  final int awaitingPayment;
  final int onHold;
  final int disputed;
  final int completed;
  final int openComplaints;

  factory SupportDashboardCounts.fromJson(Map<String, dynamic> json) {
    return SupportDashboardCounts(
      requested: (json['requested'] as num?)?.toInt() ?? 0,
      technicianAssigned: (json['technician_assigned'] as num?)?.toInt() ?? 0,
      technicianDeclined: (json['technician_declined'] as num?)?.toInt() ?? 0,
      estimateReceived: (json['estimate_received'] as num?)?.toInt() ?? 0,
      awaitingCustomerApproval:
          (json['awaiting_customer_approval'] as num?)?.toInt() ?? 0,
      inProgress: (json['in_progress'] as num?)?.toInt() ?? 0,
      workSubmitted: (json['work_submitted'] as num?)?.toInt() ?? 0,
      awaitingPayment: (json['awaiting_payment'] as num?)?.toInt() ?? 0,
      onHold: (json['on_hold'] as num?)?.toInt() ?? 0,
      disputed: (json['disputed'] as num?)?.toInt() ?? 0,
      completed: (json['completed'] as num?)?.toInt() ?? 0,
      openComplaints: (json['open_complaints'] as num?)?.toInt() ?? 0,
    );
  }
}

class EligibleTechnicianOption {
  const EligibleTechnicianOption({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.averageRating,
    required this.totalReviews,
    required this.yearsExperience,
    required this.eligible,
    this.reasons = const [],
    this.activeJobCount = 0,
    this.serviceAreas = const [],
  });

  final String id;
  final String fullName;
  final String phoneNumber;
  final String averageRating;
  final int totalReviews;
  final int yearsExperience;
  final bool eligible;
  final List<String> reasons;
  final int activeJobCount;
  final List<String> serviceAreas;

  factory EligibleTechnicianOption.fromJson(Map<String, dynamic> json) {
    return EligibleTechnicianOption(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      averageRating: (json['average_rating'] ?? '0.00').toString(),
      totalReviews: (json['total_reviews'] as num?)?.toInt() ?? 0,
      yearsExperience: (json['years_experience'] as num?)?.toInt() ?? 0,
      eligible: json['eligible'] == true,
      reasons: (json['reasons'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      activeJobCount: (json['active_job_count'] as num?)?.toInt() ?? 0,
      serviceAreas: (json['service_areas'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class ComplaintItemModel {
  const ComplaintItemModel({
    required this.id,
    required this.bookingId,
    required this.submittedByName,
    required this.subject,
    required this.description,
    required this.status,
    this.resolutionNote = '',
    this.createdAt = '',
  });

  final String id;
  final String bookingId;
  final String submittedByName;
  final String subject;
  final String description;
  final String status;
  final String resolutionNote;
  final String createdAt;

  factory ComplaintItemModel.fromJson(Map<String, dynamic> json) {
    return ComplaintItemModel(
      id: json['id'].toString(),
      bookingId: (json['booking_id'] ?? '').toString(),
      submittedByName: (json['submitted_by_name'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      status: (json['status'] ?? 'OPEN').toString(),
      resolutionNote: (json['resolution_note'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class AdminPlatformConfigModel {
  const AdminPlatformConfigModel({
    required this.activeBusinessModel,
    required this.commissionRatePercent,
    required this.commissionBasis,
    required this.payoutDayOfWeek,
    required this.supportPhone,
    required this.supportWhatsapp,
  });

  final String activeBusinessModel;
  final String commissionRatePercent;
  final String commissionBasis;
  final int payoutDayOfWeek;
  final String supportPhone;
  final String supportWhatsapp;

  factory AdminPlatformConfigModel.fromJson(Map<String, dynamic> json) {
    return AdminPlatformConfigModel(
      activeBusinessModel: (json['active_business_model'] ?? 'MANAGED').toString(),
      commissionRatePercent: (json['commission_rate_percent'] ?? '5.00').toString(),
      commissionBasis: (json['commission_basis'] ?? 'FULL_AMOUNT').toString(),
      payoutDayOfWeek: (json['payout_day_of_week'] as num?)?.toInt() ?? 0,
      supportPhone: (json['support_phone'] ?? '').toString(),
      supportWhatsapp: (json['support_whatsapp'] ?? '').toString(),
    );
  }
}

class AdminFinancialSummaryModel {
  const AdminFinancialSummaryModel({
    required this.totalCustomerPaymentsNpr,
    required this.totalRefundsNpr,
    required this.totalEligibleRevenueNpr,
    required this.totalCommissionNpr,
    required this.technicianNetEarningsNpr,
    required this.availableBalancesNpr,
    required this.pendingPayoutCount,
    required this.pendingPayoutNpr,
    required this.paidPayoutCount,
    required this.paidPayoutNpr,
    required this.failedPayoutCount,
  });

  final String totalCustomerPaymentsNpr;
  final String totalRefundsNpr;
  final String totalEligibleRevenueNpr;
  final String totalCommissionNpr;
  final String technicianNetEarningsNpr;
  final String availableBalancesNpr;
  final int pendingPayoutCount;
  final String pendingPayoutNpr;
  final int paidPayoutCount;
  final String paidPayoutNpr;
  final int failedPayoutCount;

  factory AdminFinancialSummaryModel.fromJson(Map<String, dynamic> json) {
    final payouts = json['payouts'] as Map<String, dynamic>? ?? {};
    return AdminFinancialSummaryModel(
      totalCustomerPaymentsNpr: (json['total_customer_payments_npr'] ?? '0.00').toString(),
      totalRefundsNpr: (json['total_refunds_npr'] ?? '0.00').toString(),
      totalEligibleRevenueNpr: (json['total_eligible_revenue_npr'] ?? '0.00').toString(),
      totalCommissionNpr: (json['total_gharsewa_commission_npr'] ?? '0.00').toString(),
      technicianNetEarningsNpr: (json['technician_gross_earnings_npr'] ?? '0.00').toString(),
      availableBalancesNpr: (json['available_technician_balances_npr'] ?? '0.00').toString(),
      pendingPayoutCount: (payouts['pending_count'] as num?)?.toInt() ?? 0,
      pendingPayoutNpr: (payouts['pending_npr'] ?? '0.00').toString(),
      paidPayoutCount: (payouts['paid_count'] as num?)?.toInt() ?? 0,
      paidPayoutNpr: (payouts['paid_npr'] ?? '0.00').toString(),
      failedPayoutCount: (payouts['failed_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminTechnicianSummaryModel {
  const AdminTechnicianSummaryModel({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.verificationStatus,
    required this.yearsExperience,
    required this.idDocumentType,
    required this.idDocumentNumber,
    required this.hasIdDocument,
  });

  final String id;
  final String fullName;
  final String phoneNumber;
  final String verificationStatus;
  final int yearsExperience;
  final String idDocumentType;
  final String idDocumentNumber;
  final bool hasIdDocument;

  factory AdminTechnicianSummaryModel.fromJson(Map<String, dynamic> json) {
    return AdminTechnicianSummaryModel(
      id: json['id'].toString(),
      fullName: (json['full_name'] ?? '').toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      verificationStatus: (json['verification_status'] ?? 'PENDING').toString(),
      yearsExperience: (json['years_experience'] as num?)?.toInt() ?? 0,
      idDocumentType: (json['id_document_type'] ?? '').toString(),
      idDocumentNumber: (json['id_document_number'] ?? '').toString(),
      hasIdDocument: json['has_id_document'] == true,
    );
  }
}

class SupportAdminRepository {
  SupportAdminRepository(this._client);

  final ApiClient _client;

  Future<SupportDashboardCounts> fetchSupportDashboard() async {
    try {
      final resp = await _client.dio.get(ApiConstants.supportDashboard);
      return SupportDashboardCounts.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<BookingModel>> fetchAllBookings({String? statusFilter}) async {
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

  Future<BookingModel> supportCreateBooking({
    required String customerPhone,
    required String customerFirstName,
    String customerLastName = '',
    required String serviceId,
    required String bookingType,
    required String sourceChannel,
    required String problemName,
    String description = '',
    String customerNotes = '',
    String urgency = 'NORMAL',
    required String streetAddress,
    String city = 'Ghorahi',
    String district = 'Dang',
    int? wardNumber,
    String locationLandmark = '',
    double? serviceLatitude,
    double? serviceLongitude,
  }) async {
    try {
      final resp = await _client.dio.post(
        ApiConstants.supportCreateBooking,
        data: {
          'customer_phone': customerPhone.trim(),
          'customer_first_name': customerFirstName.trim(),
          'customer_last_name': customerLastName.trim(),
          'service_id': serviceId,
          'booking_type': bookingType,
          'source_channel': sourceChannel,
          'problem_name': problemName.trim(),
          'description': description.trim(),
          'customer_notes': customerNotes.trim(),
          'urgency': urgency,
          'street_address': streetAddress.trim(),
          'city': city.trim(),
          'district': district.trim(),
          'ward_number': ?wardNumber,
          if (locationLandmark.trim().isNotEmpty)
            'location_landmark': locationLandmark.trim(),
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

  Future<BookingModel> supportUpdateBooking(
    String bookingId, {
    String? problemName,
    String? description,
    String? customerNotes,
    String? urgency,
    String? locationLandmark,
    String? inspectionFee,
  }) async {
    try {
      final resp = await _client.dio.patch(
        '${ApiConstants.bookings}$bookingId/support-edit/',
        data: {
          'problem_name': ?problemName,
          'description': ?description,
          'customer_notes': ?customerNotes,
          'urgency': ?urgency,
          'location_landmark': ?locationLandmark,
          if (inspectionFee != null)
            'inspection_fee': inspectionFee.trim().isEmpty ? null : inspectionFee.trim(),
        },
      );
      return BookingModel.fromJson(_client.unwrapData<Map<String, dynamic>>(resp));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<EligibleTechnicianOption>> fetchEligibleTechnicians(String bookingId) async {
    try {
      final resp = await _client.dio.get(
        '${ApiConstants.bookings}$bookingId/eligible-technicians/',
      );
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => EligibleTechnicianOption.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> assignTechnician(
    String bookingId, {
    required String technicianId,
    String reason = '',
    bool acceptedViaSupport = false,
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/assign-technician/',
        data: {
          'technician_id': technicianId,
          'reason': reason,
          'accepted_via_support': acceptedViaSupport,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> recordTechAccept(String bookingId, {String note = ''}) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/accept/',
        data: {'note': note},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> recordTechDecline(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/reject/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> confirmAppointment(
    String bookingId, {
    required DateTime scheduledAt,
    String note = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/confirm-appointment/',
        data: {
          'scheduled_appointment_at': scheduledAt.toUtc().toIso8601String(),
          'note': note,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> holdBooking(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/hold/',
        data: {'reason': reason},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> resumeBooking(String bookingId, {String note = ''}) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/resume/',
        data: {'note': note},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> claimBooking(
    String bookingId, {
    bool release = false,
    bool takeover = false,
    String note = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/claim/',
        data: {
          'release': release,
          'takeover': takeover,
          'note': note,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> logCommunication(
    String bookingId, {
    required String channel,
    required String party,
    required String summary,
    String notes = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/support-note/',
        data: {
          'channel': channel,
          'party': party,
          'summary': summary,
          'notes': notes,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> sendQuotationToCustomer(String bookingId, String quotationId) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/quotations/$quotationId/send/',
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> recordOfflineQuotationApproval(
    String bookingId,
    String quotationId, {
    required String approvalChannel,
    String note = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/quotations/$quotationId/approve/',
        data: {
          'approval_channel': approvalChannel,
          'note': note,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> recordOfflineQuotationRejection(
    String bookingId,
    String quotationId, {
    required String reason,
    required String approvalChannel,
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/quotations/$quotationId/reject/',
        data: {
          'reason': reason,
          'approval_channel': approvalChannel,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<ComplaintItemModel>> fetchComplaints() async {
    try {
      final resp = await _client.dio.get(ApiConstants.complaints);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw.map((e) => ComplaintItemModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // Admin APIs
  Future<AdminPlatformConfigModel> fetchAdminConfig() async {
    try {
      final resp = await _client.dio.get('${ApiConstants.adminBase}config/');
      return AdminPlatformConfigModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<AdminPlatformConfigModel> updateAdminConfig({
    String? activeBusinessModel,
    String? commissionRatePercent,
    String? commissionBasis,
    String? supportPhone,
    String? supportWhatsapp,
  }) async {
    try {
      final resp = await _client.dio.patch(
        '${ApiConstants.adminBase}config/',
        data: {
          'active_business_model': ?activeBusinessModel,
          'commission_rate_percent': ?commissionRatePercent,
          'commission_basis': ?commissionBasis,
          'support_phone': ?supportPhone,
          'support_whatsapp': ?supportWhatsapp,
        },
      );
      return AdminPlatformConfigModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> createSupportUser({
    required String phoneNumber,
    required String password,
    required String firstName,
    String lastName = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.adminBase}support-users/',
        data: {
          'phone_number': phoneNumber.trim(),
          'password': password,
          'first_name': firstName.trim(),
          'last_name': lastName.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<AdminFinancialSummaryModel> fetchAdminFinancialSummary() async {
    try {
      final resp = await _client.dio.get(ApiConstants.adminFinancialSummary);
      return AdminFinancialSummaryModel.fromJson(
        _client.unwrapData<Map<String, dynamic>>(resp),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<AdminTechnicianSummaryModel>> fetchAdminTechnicians() async {
    try {
      final resp = await _client.dio.get('${ApiConstants.adminBase}technicians/');
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => AdminTechnicianSummaryModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> decideTechnicianVerification(
    String technicianId, {
    required String decision,
    String note = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.technicians}$technicianId/verification-decision/',
        data: {'decision': decision, 'note': note},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<TechnicianPayoutModel>> fetchAdminPayouts() async {
    try {
      final resp = await _client.dio.get(ApiConstants.adminPayouts);
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => TechnicianPayoutModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<TechnicianPayoutModel>> generateWeeklyPayouts({
    bool includeCurrentWeek = false,
  }) async {
    try {
      final resp = await _client.dio.post(
        ApiConstants.adminPayouts,
        data: {'include_current_week': includeCurrentWeek},
      );
      final raw = _client.unwrapData<List<dynamic>>(resp);
      return raw
          .map((e) => TechnicianPayoutModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> processPayout(String payoutId) async {
    try {
      await _client.dio.post('${ApiConstants.adminPayouts}$payoutId/process/');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> markPayoutPaid(
    String payoutId, {
    required String transactionReference,
    String notes = '',
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.adminPayouts}$payoutId/mark-paid/',
        data: {
          'transaction_reference': transactionReference.trim(),
          'notes': notes.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> markPayoutFailed(String payoutId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.adminPayouts}$payoutId/mark-failed/',
        data: {'failure_reason': reason.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> resolveComplaint(
    String complaintId, {
    required String status,
    required String note,
  }) async {
    try {
      await _client.dio.post(
        '${ApiConstants.complaints}$complaintId/resolve/',
        data: {'status': status, 'resolution_note': note},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> refundPayment(String bookingId, String reason) async {
    try {
      await _client.dio.post(
        '${ApiConstants.bookings}$bookingId/payment/refund/',
        data: {'reason': reason.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final supportAdminRepositoryProvider = Provider<SupportAdminRepository>((ref) {
  return SupportAdminRepository(ref.watch(apiClientProvider));
});
