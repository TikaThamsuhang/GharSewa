/// Immutable domain models for Customer mobile flows.
class PlatformConfigModel {
  const PlatformConfigModel({
    this.activeBusinessModel = 'MANAGED',
    this.managedServicesEnabled = true,
    this.directMarketplaceEnabled = false,
    this.demoModeEnabled = true,
    this.supportPhone = '+9779810742182',
    this.supportWhatsapp = '+9779810742182',
    this.paymentInstructions = '',
    this.paymentQrUrl,
    this.currency = 'NPR',
  });

  final String activeBusinessModel;
  final bool managedServicesEnabled;
  final bool directMarketplaceEnabled;
  final bool demoModeEnabled;
  final String supportPhone;
  final String supportWhatsapp;
  final String paymentInstructions;
  final String? paymentQrUrl;
  final String currency;

  bool get isManaged => managedServicesEnabled || activeBusinessModel == 'MANAGED';
  bool get isDirect => directMarketplaceEnabled && activeBusinessModel == 'DIRECT';

  factory PlatformConfigModel.fromJson(Map<String, dynamic> json) {
    return PlatformConfigModel(
      activeBusinessModel: (json['active_business_model'] ?? 'MANAGED').toString(),
      managedServicesEnabled: json['managed_services_enabled'] != false,
      directMarketplaceEnabled: json['direct_marketplace_enabled'] == true,
      demoModeEnabled: json['demo_mode_enabled'] != false,
      supportPhone: (json['support_phone'] ?? '+9779810742182').toString(),
      supportWhatsapp: (json['support_whatsapp'] ?? '+9779810742182').toString(),
      paymentInstructions: (json['payment_instructions'] ?? '').toString(),
      paymentQrUrl: json['payment_qr_url']?.toString(),
      currency: (json['currency'] ?? 'NPR').toString(),
    );
  }
}

class ServiceAvailabilityModel {
  const ServiceAvailabilityModel({
    required this.serviceId,
    required this.serviceName,
    required this.availabilityStatus,
    required this.availableTechnicianCount,
    this.city = '',
    this.district = '',
    this.wardNumber,
  });

  final String serviceId;
  final String serviceName;
  final String availabilityStatus;
  final int availableTechnicianCount;
  final String city;
  final String district;
  final int? wardNumber;

  String get displayLabel => switch (availabilityStatus.toUpperCase()) {
        'AVAILABLE' => 'Available',
        'LIMITED' => 'Limited availability',
        _ => 'Unavailable',
      };

  factory ServiceAvailabilityModel.fromJson(Map<String, dynamic> json) {
    return ServiceAvailabilityModel(
      serviceId: (json['service_id'] ?? '').toString(),
      serviceName: (json['service_name'] ?? '').toString(),
      availabilityStatus: (json['availability_status'] ?? 'UNAVAILABLE').toString(),
      availableTechnicianCount: (json['available_technician_count'] as num?)?.toInt() ?? 0,
      city: (json['city'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      wardNumber: (json['ward_number'] as num?)?.toInt(),
    );
  }
}

class ServiceCategoryModel {
  const ServiceCategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    this.displayOrder = 0,
  });

  final String id;
  final String name;
  final String slug;
  final String description;
  final int displayOrder;

  factory ServiceCategoryModel.fromJson(Map<String, dynamic> json) {
    return ServiceCategoryModel(
      id: json['id'].toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class ServiceItemModel {
  const ServiceItemModel({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.categorySlug,
    required this.name,
    required this.slug,
    this.description = '',
  });

  final String id;
  final String categoryId;
  final String categoryName;
  final String categorySlug;
  final String name;
  final String slug;
  final String description;

  factory ServiceItemModel.fromJson(Map<String, dynamic> json) {
    return ServiceItemModel(
      id: json['id'].toString(),
      categoryId: (json['category_id'] ?? '').toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      categorySlug: (json['category_slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class TechnicianServiceModel {
  const TechnicianServiceModel({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.categoryName,
    required this.categorySlug,
    this.description = '',
    this.minPrice,
    this.maxPrice,
  });

  final String id;
  final String serviceId;
  final String serviceName;
  final String categoryName;
  final String categorySlug;
  final String description;
  final String? minPrice;
  final String? maxPrice;

  String get priceRangeLabel {
    if (minPrice != null && maxPrice != null) {
      return 'NPR $minPrice – $maxPrice';
    }
    if (minPrice != null) return 'From NPR $minPrice';
    if (maxPrice != null) return 'Up to NPR $maxPrice';
    return 'Quote on request';
  }

  factory TechnicianServiceModel.fromJson(Map<String, dynamic> json) {
    return TechnicianServiceModel(
      id: json['id'].toString(),
      serviceId: json['service_id'].toString(),
      serviceName: (json['service_name'] ?? '').toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      categorySlug: (json['category_slug'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      minPrice: json['min_price']?.toString(),
      maxPrice: json['max_price']?.toString(),
    );
  }
}

class TechnicianAreaModel {
  const TechnicianAreaModel({
    required this.id,
    required this.city,
    required this.district,
    this.wardNumber,
  });

  final String id;
  final String city;
  final String district;
  final int? wardNumber;

  String get label => wardNumber != null ? '$city-$wardNumber, $district' : '$city, $district';

  factory TechnicianAreaModel.fromJson(Map<String, dynamic> json) {
    return TechnicianAreaModel(
      id: json['id'].toString(),
      city: (json['city'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      wardNumber: (json['ward_number'] as num?)?.toInt(),
    );
  }
}

class PublicTechnicianModel {
  const PublicTechnicianModel({
    required this.id,
    required this.fullName,
    this.profilePhoto,
    required this.bio,
    required this.yearsExperience,
    required this.isVerified,
    required this.isAvailable,
    required this.averageRating,
    required this.totalReviews,
    required this.services,
    required this.serviceAreas,
  });

  final String id;
  final String fullName;
  final String? profilePhoto;
  final String bio;
  final int yearsExperience;
  final bool isVerified;
  final bool isAvailable;
  final String averageRating;
  final int totalReviews;
  final List<TechnicianServiceModel> services;
  final List<TechnicianAreaModel> serviceAreas;

  factory PublicTechnicianModel.fromJson(Map<String, dynamic> json) {
    return PublicTechnicianModel(
      id: json['id'].toString(),
      fullName: (json['full_name'] ?? '').toString(),
      profilePhoto: json['profile_photo']?.toString(),
      bio: (json['bio'] ?? '').toString(),
      yearsExperience: (json['years_experience'] as num?)?.toInt() ?? 0,
      isVerified: json['is_verified'] == true,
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

class ReviewModel {
  const ReviewModel({
    required this.id,
    required this.customerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String customerName;
  final int rating;
  final String comment;
  final String createdAt;

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    return ReviewModel(
      id: json['id'].toString(),
      customerName: (json['customer_name'] ?? 'Customer').toString(),
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: (json['comment'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class AddressModel {
  const AddressModel({
    required this.id,
    required this.label,
    required this.streetAddress,
    this.wardNumber,
    required this.city,
    required this.district,
    required this.province,
    this.latitude,
    this.longitude,
    required this.isDefault,
  });

  final String id;
  final String label;
  final String streetAddress;
  final int? wardNumber;
  final String city;
  final String district;
  final String province;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  String get fullLine {
    final ward = wardNumber != null ? '-$wardNumber' : '';
    return '$streetAddress, $city$ward, $district';
  }

  factory AddressModel.fromJson(Map<String, dynamic> json) {
    return AddressModel(
      id: json['id'].toString(),
      label: (json['label'] ?? '').toString(),
      streetAddress: (json['street_address'] ?? '').toString(),
      wardNumber: (json['ward_number'] as num?)?.toInt(),
      city: (json['city'] ?? 'Ghorahi').toString(),
      district: (json['district'] ?? 'Dang').toString(),
      province: (json['province'] ?? 'Lumbini').toString(),
      latitude: json['latitude'] == null
          ? null
          : double.tryParse(json['latitude'].toString()),
      longitude: json['longitude'] == null
          ? null
          : double.tryParse(json['longitude'].toString()),
      isDefault: json['is_default'] == true,
    );
  }
}

class BookingAttachmentModel {
  const BookingAttachmentModel({
    required this.id,
    this.uploadedByName,
    this.providedByName,
    this.providedByRole,
    this.sourceChannel = '',
    required this.fileUrl,
    required this.attachmentType,
    this.description = '',
    required this.createdAt,
  });

  final String id;
  final String? uploadedByName;
  final String? providedByName;
  final String? providedByRole;
  final String sourceChannel;
  final String fileUrl;
  final String attachmentType;
  final String description;
  final String createdAt;

  factory BookingAttachmentModel.fromJson(Map<String, dynamic> json) {
    return BookingAttachmentModel(
      id: json['id'].toString(),
      uploadedByName: json['uploaded_by_name']?.toString(),
      providedByName: json['provided_by_name']?.toString(),
      providedByRole: json['provided_by_role']?.toString(),
      sourceChannel: (json['source_channel'] ?? '').toString(),
      fileUrl: (json['file'] ?? '').toString(),
      attachmentType: (json['attachment_type'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class BookingModel {
  const BookingModel({
    required this.id,
    this.businessModel = 'DIRECT',
    this.sourceChannel = 'APP',
    required this.bookingType,
    required this.status,
    this.customerName = '',
    this.customerPhone = '',
    this.customerPhoto,
    required this.technicianId,
    required this.technicianName,
    required this.technicianVerified,
    this.technicianPhoto,
    this.serviceId = '',
    required this.serviceName,
    this.problemName = '',
    required this.address,
    this.locationLandmark = '',
    this.description = '',
    this.customerNotes = '',
    this.urgency = 'NORMAL',
    this.preferredDatetime,
    this.serviceLatitude,
    this.serviceLongitude,
    this.inspectionFee,
    this.inspectionFeeApprovedAt,
    this.inspectionScheduledAt,
    this.inspectionCompletedAt,
    this.inspectionNotes = '',
    this.scheduledAppointmentAt,
    this.onHoldReason = '',
    this.onHoldAt,
    this.directAgreedPrice,
    this.directAgreementDescription = '',
    this.directAgreementProposedAt,
    this.directAgreementApprovedAt,
    this.finalPrice,
    this.technicianCompletedAt,
    this.customerConfirmedAt,
    this.rejectionReason = '',
    this.cancellationReason = '',
    this.disputeReason = '',
    this.resolutionNote = '',
    this.attachments = const [],
    this.paymentSummary,
    required this.createdAt,
  });

  final String id;
  final String businessModel;
  final String sourceChannel;
  final String bookingType;
  final String status;
  final String customerName;
  final String customerPhone;
  final String? customerPhoto;
  final String technicianId;
  final String technicianName;
  final bool technicianVerified;
  final String? technicianPhoto;
  final String serviceId;
  final String serviceName;
  final String problemName;
  final AddressModel address;
  final String locationLandmark;
  final String description;
  final String customerNotes;
  final String urgency;
  final String? preferredDatetime;
  final double? serviceLatitude;
  final double? serviceLongitude;
  final String? inspectionFee;
  final String? inspectionFeeApprovedAt;
  final String? inspectionScheduledAt;
  final String? inspectionCompletedAt;
  final String inspectionNotes;
  final String? scheduledAppointmentAt;
  final String onHoldReason;
  final String? onHoldAt;
  final String? directAgreedPrice;
  final String directAgreementDescription;
  final String? directAgreementProposedAt;
  final String? directAgreementApprovedAt;
  final String? finalPrice;
  final String? technicianCompletedAt;
  final String? customerConfirmedAt;
  final String rejectionReason;
  final String cancellationReason;
  final String disputeReason;
  final String resolutionNote;
  final List<BookingAttachmentModel> attachments;
  final PaymentSummaryModel? paymentSummary;
  final String createdAt;

  bool get isManaged => businessModel == 'MANAGED';

  String get bookingTypeLabel => bookingType == 'INSPECTION_FIRST'
      ? 'Inspection First'
      : 'Price Estimate Required';

  List<BookingAttachmentModel> get beforePhotos =>
      attachments.where((a) => a.attachmentType == 'BEFORE_PHOTO').toList();

  List<BookingAttachmentModel> get afterPhotos =>
      attachments.where((a) => a.attachmentType == 'AFTER_PHOTO').toList();

  List<BookingAttachmentModel> get customerPhotos =>
      attachments.where((a) => a.attachmentType == 'CUSTOMER_PHOTO').toList();

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: json['id'].toString(),
      businessModel: (json['business_model'] ?? 'MANAGED').toString(),
      sourceChannel: (json['source_channel'] ?? 'APP').toString(),
      bookingType: (json['booking_type'] ?? 'QUOTE_REQUIRED').toString(),
      status: (json['status'] ?? 'REQUESTED').toString(),
      customerName: (json['customer_name'] ?? '').toString(),
      customerPhone: (json['customer_phone'] ?? '').toString(),
      customerPhoto: json['customer_photo']?.toString(),
      technicianId: (json['technician_id'] ?? '').toString(),
      technicianName: (json['technician_name'] ?? '').toString(),
      technicianVerified: json['technician_verified'] == true,
      technicianPhoto: json['technician_photo']?.toString(),
      serviceId: (json['service_id'] ?? '').toString(),
      serviceName: (json['service_name'] ?? '').toString(),
      problemName: (json['problem_name'] ?? '').toString(),
      address: AddressModel.fromJson(json['address'] as Map<String, dynamic>),
      locationLandmark: (json['location_landmark'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      customerNotes: (json['customer_notes'] ?? '').toString(),
      urgency: (json['urgency'] ?? 'NORMAL').toString(),
      preferredDatetime: json['preferred_datetime']?.toString(),
      serviceLatitude: double.tryParse((json['service_latitude'] ?? '').toString()),
      serviceLongitude: double.tryParse((json['service_longitude'] ?? '').toString()),
      inspectionFee: json['inspection_fee']?.toString(),
      inspectionFeeApprovedAt: json['inspection_fee_approved_at']?.toString(),
      inspectionScheduledAt: json['inspection_scheduled_at']?.toString(),
      inspectionCompletedAt: json['inspection_completed_at']?.toString(),
      inspectionNotes: (json['inspection_notes'] ?? '').toString(),
      scheduledAppointmentAt: json['scheduled_appointment_at']?.toString(),
      onHoldReason: (json['on_hold_reason'] ?? '').toString(),
      onHoldAt: json['on_hold_at']?.toString(),
      directAgreedPrice: json['direct_agreed_price']?.toString(),
      directAgreementDescription: (json['direct_agreement_description'] ?? '').toString(),
      directAgreementProposedAt: json['direct_agreement_proposed_at']?.toString(),
      directAgreementApprovedAt: json['direct_agreement_approved_at']?.toString(),
      finalPrice: json['final_price']?.toString(),
      technicianCompletedAt: json['technician_completed_at']?.toString(),
      customerConfirmedAt: json['customer_confirmed_at']?.toString(),
      rejectionReason: (json['rejection_reason'] ?? '').toString(),
      cancellationReason: (json['cancellation_reason'] ?? '').toString(),
      disputeReason: (json['dispute_reason'] ?? '').toString(),
      resolutionNote: (json['resolution_note'] ?? '').toString(),
      attachments: (json['attachments'] as List<dynamic>? ?? [])
          .map((e) => BookingAttachmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      paymentSummary: json['payment_summary'] is Map<String, dynamic>
          ? PaymentSummaryModel.fromJson(json['payment_summary'] as Map<String, dynamic>)
          : null,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class PaymentSummaryModel {
  const PaymentSummaryModel({
    required this.id,
    required this.amount,
    this.currency = 'NPR',
    required this.paymentMethod,
    required this.status,
    this.transactionReference = '',
    this.isDemo = false,
    this.failureReason = '',
    this.receiptUrl,
    this.paidAt,
  });

  final String id;
  final String amount;
  final String currency;
  final String paymentMethod;
  final String status;
  final String transactionReference;
  final bool isDemo;
  final String failureReason;
  final String? receiptUrl;
  final String? paidAt;

  String get methodLabel {
    final suffix = isDemo ? ' (Demo)' : '';
    return switch (paymentMethod.toUpperCase()) {
      'DEMO' => 'Demo Payment',
      'ESEWA' => 'eSewa$suffix',
      'KHALTI' => 'Khalti$suffix',
      'BANK_TRANSFER' => 'Bank Transfer$suffix',
      'CASH' => 'Cash',
      _ => paymentMethod,
    };
  }

  factory PaymentSummaryModel.fromJson(Map<String, dynamic> json) {
    return PaymentSummaryModel(
      id: json['id'].toString(),
      amount: (json['amount'] ?? '0.00').toString(),
      currency: (json['currency'] ?? 'NPR').toString(),
      paymentMethod: (json['payment_method'] ?? 'DEMO').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      transactionReference: (json['transaction_reference'] ?? '').toString(),
      isDemo: json['is_demo'] == true,
      failureReason: (json['failure_reason'] ?? '').toString(),
      receiptUrl: json['receipt_url']?.toString(),
      paidAt: json['paid_at']?.toString(),
    );
  }
}

class PaymentMethodOption {
  const PaymentMethodOption({
    required this.code,
    required this.label,
    required this.isDemo,
  });

  final String code;
  final String label;
  final bool isDemo;

  factory PaymentMethodOption.fromJson(Map<String, dynamic> json) {
    return PaymentMethodOption(
      code: (json['code'] ?? 'DEMO').toString(),
      label: (json['label'] ?? 'Demo Mode').toString(),
      isDemo: json['is_demo'] == true,
    );
  }
}

class PaymentConfigModel {
  const PaymentConfigModel({
    required this.demoModeEnabled,
    this.currency = 'NPR',
    this.availableMethods = const [],
  });

  final bool demoModeEnabled;
  final String currency;
  final List<PaymentMethodOption> availableMethods;

  factory PaymentConfigModel.fromJson(Map<String, dynamic> json) {
    return PaymentConfigModel(
      demoModeEnabled: json['demo_mode_enabled'] == true,
      currency: (json['currency'] ?? 'NPR').toString(),
      availableMethods: (json['available_methods'] as List<dynamic>? ?? [])
          .map((e) => PaymentMethodOption.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class OnlinePaymentVerificationResult {
  const OnlinePaymentVerificationResult({
    required this.payment,
    required this.booking,
    required this.newlyVerified,
  });

  final PaymentSummaryModel payment;
  final BookingModel booking;
  final bool newlyVerified;

  factory OnlinePaymentVerificationResult.fromJson(Map<String, dynamic> json) {
    return OnlinePaymentVerificationResult(
      payment: PaymentSummaryModel.fromJson(json['payment'] as Map<String, dynamic>),
      booking: BookingModel.fromJson(json['booking'] as Map<String, dynamic>),
      newlyVerified: json['newly_verified'] == true,
    );
  }
}

class BookingActivityLogModel {
  const BookingActivityLogModel({
    required this.id,
    this.actorName,
    this.decisionMakerName,
    this.decisionMakerRole,
    this.recordedByName,
    this.communicationChannel = '',
    this.decisionTimestamp,
    required this.action,
    required this.fromStatus,
    required this.toStatus,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String? actorName;
  final String? decisionMakerName;
  final String? decisionMakerRole;
  final String? recordedByName;
  final String communicationChannel;
  final String? decisionTimestamp;
  final String action;
  final String fromStatus;
  final String toStatus;
  final String note;
  final String createdAt;

  factory BookingActivityLogModel.fromJson(Map<String, dynamic> json) {
    return BookingActivityLogModel(
      id: json['id'].toString(),
      actorName: json['actor_name']?.toString(),
      decisionMakerName: json['decision_maker_name']?.toString(),
      decisionMakerRole: json['decision_maker_role']?.toString(),
      recordedByName: json['recorded_by_name']?.toString(),
      communicationChannel: (json['communication_channel'] ?? '').toString(),
      decisionTimestamp: json['decision_timestamp']?.toString(),
      action: (json['action'] ?? '').toString(),
      fromStatus: (json['from_status'] ?? '').toString(),
      toStatus: (json['to_status'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class QuotationItemModel {
  const QuotationItemModel({
    required this.name,
    this.description = '',
    this.quantity = 1,
    this.unit = '',
    required this.unitPrice,
    required this.total,
  });

  final String name;
  final String description;
  final double quantity;
  final String unit;
  final String unitPrice;
  final String total;

  String get quantityDisplay {
    final qtyText = quantity % 1 == 0 ? quantity.toInt().toString() : quantity.toString();
    return unit.trim().isNotEmpty ? '$qtyText ${unit.trim()}' : qtyText;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'quantity': quantity,
        if (unit.trim().isNotEmpty) 'unit': unit.trim(),
        'unit_price': unitPrice,
        'total': total,
      };

  factory QuotationItemModel.fromJson(Map<String, dynamic> json) {
    return QuotationItemModel(
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      quantity: double.tryParse((json['quantity'] ?? '1').toString()) ?? 1,
      unit: (json['unit'] ?? '').toString(),
      unitPrice: (json['unit_price'] ?? '0.00').toString(),
      total: (json['total'] ?? '0.00').toString(),
    );
  }
}

class QuotationModel {
  const QuotationModel({
    required this.id,
    required this.bookingId,
    required this.version,
    this.isChangeOrder = false,
    required this.labourCost,
    required this.materialCost,
    required this.additionalCost,
    this.additionalChargeDescription = '',
    required this.totalAmount,
    this.items = const [],
    this.description = '',
    this.termsAndConditions = '',
    required this.validUntil,
    required this.status,
    this.approvalChannel = 'APP',
    this.rejectionReason = '',
    this.sentToCustomerAt,
    this.customerResponseAt,
  });

  final String id;
  final String bookingId;
  final int version;
  final bool isChangeOrder;
  final String labourCost;
  final String materialCost;
  final String additionalCost;
  final String additionalChargeDescription;
  final String totalAmount;
  final List<QuotationItemModel> items;
  final String description;
  final String termsAndConditions;
  final String validUntil;
  final String status;
  final String approvalChannel;
  final String rejectionReason;
  final String? sentToCustomerAt;
  final String? customerResponseAt;

  factory QuotationModel.fromJson(Map<String, dynamic> json) {
    return QuotationModel(
      id: json['id'].toString(),
      bookingId: (json['booking_id'] ?? '').toString(),
      version: (json['version'] as num?)?.toInt() ?? 1,
      isChangeOrder: json['is_change_order'] == true,
      labourCost: (json['labour_cost'] ?? '0.00').toString(),
      materialCost: (json['material_cost'] ?? '0.00').toString(),
      additionalCost: (json['additional_cost'] ?? '0.00').toString(),
      additionalChargeDescription: (json['additional_charge_description'] ?? '').toString(),
      totalAmount: (json['total_amount'] ?? '0.00').toString(),
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => QuotationItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      description: (json['description'] ?? '').toString(),
      termsAndConditions: (json['terms_and_conditions'] ?? '').toString(),
      validUntil: (json['valid_until'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      approvalChannel: (json['approval_channel'] ?? 'APP').toString(),
      rejectionReason: (json['rejection_reason'] ?? '').toString(),
      sentToCustomerAt: json['sent_to_customer_at']?.toString(),
      customerResponseAt: json['customer_response_at']?.toString(),
    );
  }
}

class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.notificationType,
    this.referenceId,
    this.referenceType = '',
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String notificationType;
  final String? referenceId;
  final String referenceType;
  final bool isRead;
  final String createdAt;

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'].toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      notificationType: (json['notification_type'] ?? 'GENERAL').toString(),
      referenceId: json['reference_id']?.toString(),
      referenceType: (json['reference_type'] ?? '').toString(),
      isRead: json['is_read'] == true,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}
