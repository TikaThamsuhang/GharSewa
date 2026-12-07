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
