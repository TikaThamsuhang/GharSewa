import '../../customer/models/customer_models.dart';

class TechnicianOwnProfileModel {
  const TechnicianOwnProfileModel({
    required this.id,
    required this.phoneNumber,
    required this.fullName,
    this.profilePhoto,
    required this.bio,
    required this.yearsExperience,
    required this.verificationStatus,
    required this.verificationNote,
    required this.isVerified,
    required this.idDocumentType,
    required this.hasIdDocument,
    required this.isAvailable,
    required this.averageRating,
    required this.totalReviews,
    required this.services,
    required this.serviceAreas,
  });

  final String id;
  final String phoneNumber;
  final String fullName;
  final String? profilePhoto;
  final String bio;
  final int yearsExperience;
  final String verificationStatus;
  final String verificationNote;
  final bool isVerified;
  final String idDocumentType;
  final bool hasIdDocument;
  final bool isAvailable;
  final String averageRating;
  final int totalReviews;
  final List<TechnicianServiceModel> services;
  final List<TechnicianAreaModel> serviceAreas;

  factory TechnicianOwnProfileModel.fromJson(Map<String, dynamic> json) {
    return TechnicianOwnProfileModel(
      id: json['id'].toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      profilePhoto: json['profile_photo']?.toString(),
      bio: (json['bio'] ?? '').toString(),
      yearsExperience: (json['years_experience'] as num?)?.toInt() ?? 0,
      verificationStatus: (json['verification_status'] ?? 'PENDING_VERIFICATION').toString(),
      verificationNote: (json['verification_note'] ?? '').toString(),
      isVerified: json['is_verified'] == true,
      idDocumentType: (json['id_document_type'] ?? '').toString(),
      hasIdDocument: json['has_id_document'] == true,
      isAvailable: json['is_available'] == true,
      averageRating: (json['average_rating'] ?? '0.00').toString(),
      totalReviews: (json['total_reviews'] as num?)?.toInt() ?? 0,
      services: (json['services'] as List<dynamic>? ?? [])
          .map((e) => TechnicianServiceModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      serviceAreas: (json['service_areas'] as List<dynamic>? ?? [])
          .map((e) => TechnicianAreaModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class VerificationLogModel {
  const VerificationLogModel({
    required this.id,
    this.actorName,
    required this.action,
    required this.fromStatus,
    required this.toStatus,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String? actorName;
  final String action;
  final String fromStatus;
  final String toStatus;
  final String reason;
  final String createdAt;

  factory VerificationLogModel.fromJson(Map<String, dynamic> json) {
    return VerificationLogModel(
      id: json['id'].toString(),
      actorName: json['actor_name']?.toString(),
      action: (json['action'] ?? '').toString(),
      fromStatus: (json['from_status'] ?? '').toString(),
      toStatus: (json['to_status'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class ServiceCatalogItemModel {
  const ServiceCatalogItemModel({
    required this.id,
    required this.categoryName,
    required this.name,
    required this.description,
  });

  final String id;
  final String categoryName;
  final String name;
  final String description;

  factory ServiceCatalogItemModel.fromJson(Map<String, dynamic> json) {
    return ServiceCatalogItemModel(
      id: json['id'].toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class PaymentRecordModel {
  const PaymentRecordModel({
    required this.id,
    required this.bookingId,
    required this.serviceName,
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.status,
    this.paidAt,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String serviceName;
  final String amount;
  final String currency;
  final String paymentMethod;
  final String status;
  final String? paidAt;
  final String createdAt;

  factory PaymentRecordModel.fromJson(Map<String, dynamic> json) {
    return PaymentRecordModel(
      id: json['id'].toString(),
      bookingId: (json['booking_id'] ?? '').toString(),
      serviceName: (json['service_name'] ?? '').toString(),
      amount: (json['amount'] ?? '0.00').toString(),
      currency: (json['currency'] ?? 'NPR').toString(),
      paymentMethod: (json['payment_method'] ?? 'CASH').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      paidAt: json['paid_at']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class TechnicianScheduleModel {
  const TechnicianScheduleModel({
    required this.id,
    required this.dayOfWeek,
    required this.dayName,
    required this.isWorking,
    this.startTime = '09:00:00',
    this.endTime = '18:00:00',
  });

  final String id;
  final int dayOfWeek;
  final String dayName;
  final bool isWorking;
  final String startTime;
  final String endTime;

  String get shortHours => isWorking
      ? '${startTime.length >= 5 ? startTime.substring(0, 5) : startTime}–${endTime.length >= 5 ? endTime.substring(0, 5) : endTime}'
      : 'Day Off';

  factory TechnicianScheduleModel.fromJson(Map<String, dynamic> json) {
    return TechnicianScheduleModel(
      id: (json['id'] ?? '').toString(),
      dayOfWeek: (json['day_of_week'] as num?)?.toInt() ?? 0,
      dayName: (json['day_name'] ?? '').toString(),
      isWorking: json['is_working'] != false,
      startTime: (json['start_time'] ?? '09:00:00').toString(),
      endTime: (json['end_time'] ?? '18:00:00').toString(),
    );
  }
}

class TechnicianUnavailablePeriodModel {
  const TechnicianUnavailablePeriodModel({
    required this.id,
    required this.startDatetime,
    required this.endDatetime,
    this.reason = '',
  });

  final String id;
  final String startDatetime;
  final String endDatetime;
  final String reason;

  factory TechnicianUnavailablePeriodModel.fromJson(Map<String, dynamic> json) {
    return TechnicianUnavailablePeriodModel(
      id: json['id'].toString(),
      startDatetime: (json['start_datetime'] ?? '').toString(),
      endDatetime: (json['end_datetime'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
    );
  }
}

class TechnicianPayoutMethodModel {
  const TechnicianPayoutMethodModel({
    required this.id,
    required this.methodType,
    required this.accountHolderName,
    this.bankName = '',
    this.branchName = '',
    this.accountNumber = '',
    this.walletNumber = '',
    this.isDefault = true,
  });

  final String id;
  final String methodType;
  final String accountHolderName;
  final String bankName;
  final String branchName;
  final String accountNumber;
  final String walletNumber;
  final bool isDefault;

  String get displaySummary {
    if (methodType == 'BANK_TRANSFER') {
      return '$bankName • $accountNumber';
    }
    return '$methodType • $walletNumber';
  }

  factory TechnicianPayoutMethodModel.fromJson(Map<String, dynamic> json) {
    return TechnicianPayoutMethodModel(
      id: json['id'].toString(),
      methodType: (json['method_type'] ?? 'BANK_TRANSFER').toString(),
      accountHolderName: (json['account_holder_name'] ?? '').toString(),
      bankName: (json['bank_name'] ?? '').toString(),
      branchName: (json['branch_name'] ?? '').toString(),
      accountNumber: (json['account_number'] ?? '').toString(),
      walletNumber: (json['wallet_number'] ?? '').toString(),
      isDefault: json['is_default'] != false,
    );
  }
}

class TechnicianEarningModel {
  const TechnicianEarningModel({
    required this.id,
    required this.bookingId,
    required this.bookingServiceName,
    required this.grossAmount,
    required this.commissionRatePercent,
    required this.commissionBasis,
    required this.commissionAmount,
    required this.netEarning,
    required this.status,
    required this.earnedDate,
    required this.weekStartDate,
    required this.weekEndDate,
  });

  final String id;
  final String bookingId;
  final String bookingServiceName;
  final String grossAmount;
  final String commissionRatePercent;
  final String commissionBasis;
  final String commissionAmount;
  final String netEarning;
  final String status;
  final String earnedDate;
  final String weekStartDate;
  final String weekEndDate;

  factory TechnicianEarningModel.fromJson(Map<String, dynamic> json) {
    return TechnicianEarningModel(
      id: json['id'].toString(),
      bookingId: (json['booking_id'] ?? '').toString(),
      bookingServiceName: (json['service_name'] ?? '').toString(),
      grossAmount: (json['gross_amount'] ?? '0.00').toString(),
      commissionRatePercent: (json['commission_rate_percent'] ?? '5.00').toString(),
      commissionBasis: (json['commission_basis'] ?? 'FULL_AMOUNT').toString(),
      commissionAmount: (json['commission_amount'] ?? '0.00').toString(),
      netEarning: (json['net_earning'] ?? '0.00').toString(),
      status: (json['status'] ?? 'AVAILABLE').toString(),
      earnedDate: (json['earned_date'] ?? '').toString(),
      weekStartDate: (json['week_start_date'] ?? '').toString(),
      weekEndDate: (json['week_end_date'] ?? '').toString(),
    );
  }
}

class TechnicianEarningsBundle {
  const TechnicianEarningsBundle({
    required this.grossTotal,
    required this.commissionTotal,
    required this.netTotal,
    required this.availableNetTotal,
    required this.includedInPayoutNetTotal,
    required this.paidNetTotal,
    required this.results,
  });

  final String grossTotal;
  final String commissionTotal;
  final String netTotal;
  final String availableNetTotal;
  final String includedInPayoutNetTotal;
  final String paidNetTotal;
  final List<TechnicianEarningModel> results;

  factory TechnicianEarningsBundle.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? {};
    return TechnicianEarningsBundle(
      grossTotal: (summary['gross_earnings_npr'] ?? '0.00').toString(),
      commissionTotal: (summary['total_commission_npr'] ?? '0.00').toString(),
      netTotal: (summary['total_net_earnings_npr'] ?? '0.00').toString(),
      availableNetTotal: (summary['available_earnings_npr'] ?? '0.00').toString(),
      includedInPayoutNetTotal:
          (summary['included_in_payout_npr'] ?? '0.00').toString(),
      paidNetTotal: (summary['total_paid_out_npr'] ?? '0.00').toString(),
      results: (json['results'] as List<dynamic>? ?? [])
          .map((e) => TechnicianEarningModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TechnicianPayoutModel {
  const TechnicianPayoutModel({
    required this.id,
    this.technicianName = '',
    this.technicianPhone = '',
    required this.periodStart,
    required this.periodEnd,
    required this.methodType,
    this.methodSummary = '',
    required this.grossAmount,
    required this.commissionAmount,
    required this.netAmount,
    this.payoutReference = '',
    required this.status,
    this.paidAt,
    this.failureReason = '',
    this.notes = '',
  });

  final String id;
  final String technicianName;
  final String technicianPhone;
  final String periodStart;
  final String periodEnd;
  final String methodType;
  final String methodSummary;
  final String grossAmount;
  final String commissionAmount;
  final String netAmount;
  final String payoutReference;
  final String status;
  final String? paidAt;
  final String failureReason;
  final String notes;

  factory TechnicianPayoutModel.fromJson(Map<String, dynamic> json) {
    final snap = json['method_snapshot'] as Map<String, dynamic>? ?? {};
    final mType = (snap['method_type'] ?? 'BANK_TRANSFER').toString();
    final mSummary = mType == 'BANK_TRANSFER'
        ? '${snap['bank_name'] ?? ''} ${snap['account_number'] ?? ''}'.trim()
        : '${snap['wallet_number'] ?? ''}'.trim();
    return TechnicianPayoutModel(
      id: json['id'].toString(),
      technicianName: (json['technician_name'] ?? '').toString(),
      technicianPhone: (json['technician_phone'] ?? '').toString(),
      periodStart: (json['period_start'] ?? '').toString(),
      periodEnd: (json['period_end'] ?? '').toString(),
      methodType: mType,
      methodSummary: mSummary,
      grossAmount: (json['gross_earnings'] ?? '0.00').toString(),
      commissionAmount: (json['commission_total'] ?? '0.00').toString(),
      netAmount: (json['net_payable_amount'] ?? '0.00').toString(),
      payoutReference: (json['transaction_reference'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      paidAt: json['paid_at']?.toString(),
      failureReason: (json['failure_reason'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }
}
