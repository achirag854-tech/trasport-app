// Core domain enums and immutable data models for the Truck & Goods Marketplace.
// All monetary values are stored in integer paise (`int`), never floating point.

enum UserRole { customer, driver, admin }

enum AccountStatus { active, suspended, deleted }

enum VerificationStatus { pending, verified, rejected, suspended }

enum RequestStatus {
  open,
  booked,
  driverArriving,
  pickedUp,
  inTransit,
  delivered,
  completed,
  cancelled,
}

enum NegotiationStatus {
  pending,
  countered,
  accepted,
  declined,
  expired,
  closed,
}

enum PaymentStatus { pending, paid, refunded, failed }

enum DocumentType {
  identity,
  licence,
  rc,
  insurance,
  permit,
  goodsPhoto,
  deliveryProof,
  lrBilty,
}

enum DocumentStatus { pending, approved, rejected }

enum ComplaintStatus { open, investigating, resolved, dismissed }

extension RequestStatusX on RequestStatus {
  bool get isActiveTrip =>
      this == RequestStatus.booked ||
      this == RequestStatus.driverArriving ||
      this == RequestStatus.pickedUp ||
      this == RequestStatus.inTransit;

  bool get allowsGpsTracking =>
      this == RequestStatus.driverArriving ||
      this == RequestStatus.pickedUp ||
      this == RequestStatus.inTransit;

  bool get isTerminal =>
      this == RequestStatus.completed || this == RequestStatus.cancelled;

  String get code => switch (this) {
        RequestStatus.open => 'OPEN',
        RequestStatus.booked => 'BOOKED',
        RequestStatus.driverArriving => 'DRIVER_ARRIVING',
        RequestStatus.pickedUp => 'PICKED_UP',
        RequestStatus.inTransit => 'IN_TRANSIT',
        RequestStatus.delivered => 'DELIVERED',
        RequestStatus.completed => 'COMPLETED',
        RequestStatus.cancelled => 'CANCELLED',
      };
}

class UserProfile {
  const UserProfile({
    required this.userId,
    required this.role,
    required this.status,
    required this.fullName,
    required this.phone,
    required this.city,
    required this.preferredLanguage,
    this.suspensionReason,
  });

  final String userId;
  final UserRole role;
  final AccountStatus status;
  final String fullName;
  final String phone;
  final String city;
  final String preferredLanguage; // 'en', 'hi', 'gu'
  final String? suspensionReason;

  UserProfile copyWith({
    AccountStatus? status,
    String? fullName,
    String? phone,
    String? city,
    String? preferredLanguage,
    String? suspensionReason,
  }) {
    return UserProfile(
      userId: userId,
      role: role,
      status: status ?? this.status,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      suspensionReason: suspensionReason ?? this.suspensionReason,
    );
  }
}

class DriverProfile {
  const DriverProfile({
    required this.userId,
    required this.verificationStatus,
    required this.isOnline,
    required this.licenceNumber,
    required this.ratingAvg,
    required this.completedTrips,
    this.rejectionReason,
  });

  final String userId;
  final VerificationStatus verificationStatus;
  final bool isOnline;
  final String licenceNumber;
  final double ratingAvg;
  final int completedTrips;
  final String? rejectionReason;

  bool get isVerified => verificationStatus == VerificationStatus.verified;

  DriverProfile copyWith({
    VerificationStatus? verificationStatus,
    bool? isOnline,
    String? licenceNumber,
    double? ratingAvg,
    int? completedTrips,
    String? rejectionReason,
  }) {
    return DriverProfile(
      userId: userId,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      isOnline: isOnline ?? this.isOnline,
      licenceNumber: licenceNumber ?? this.licenceNumber,
      ratingAvg: ratingAvg ?? this.ratingAvg,
      completedTrips: completedTrips ?? this.completedTrips,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}

class Vehicle {
  const Vehicle({
    required this.id,
    required this.driverId,
    required this.registrationNumber,
    required this.vehicleType,
    required this.capacityTonnes,
    required this.verificationStatus,
    this.rcDocName,
    this.insuranceDocName,
    this.permitDocName,
  });

  final String id;
  final String driverId;
  final String registrationNumber;
  final String vehicleType;
  final double capacityTonnes;
  final VerificationStatus verificationStatus;
  final String? rcDocName;
  final String? insuranceDocName;
  final String? permitDocName;

  bool get isVerified => verificationStatus == VerificationStatus.verified;

  Vehicle copyWith({
    VerificationStatus? verificationStatus,
    String? rcDocName,
    String? insuranceDocName,
    String? permitDocName,
  }) {
    return Vehicle(
      id: id,
      driverId: driverId,
      registrationNumber: registrationNumber,
      vehicleType: vehicleType,
      capacityTonnes: capacityTonnes,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      rcDocName: rcDocName ?? this.rcDocName,
      insuranceDocName: insuranceDocName ?? this.insuranceDocName,
      permitDocName: permitDocName ?? this.permitDocName,
    );
  }
}

class GoodsDetails {
  const GoodsDetails({
    required this.goodsType,
    required this.description,
    required this.weightValue,
    required this.weightUnit,
    required this.quantity,
    required this.dimensionsText,
    required this.vehicleTypeRequired,
    required this.loadingUnloadingNeeded,
    required this.handlingInstructions,
    required this.photoLabels,
  });

  final String goodsType;
  final String description;
  final double weightValue;
  final String weightUnit; // 'tonnes' or 'kg'
  final int quantity;
  final String dimensionsText;
  final String vehicleTypeRequired;
  final bool loadingUnloadingNeeded;
  final String handlingInstructions;
  final List<String> photoLabels;

  double get weightInTonnes =>
      weightUnit == 'kg' ? weightValue / 1000.0 : weightValue;

  String get formattedWeight {
    final clean = weightValue == weightValue.roundToDouble()
        ? weightValue.toInt().toString()
        : weightValue.toStringAsFixed(1);
    return '$clean $weightUnit';
  }
}

class TransportRequest {
  const TransportRequest({
    required this.id,
    required this.customerId,
    required this.pickupCity,
    required this.deliveryCity,
    required this.pickupAddressPrivate,
    required this.deliveryAddressPrivate,
    required this.senderNamePrivate,
    required this.senderPhonePrivate,
    required this.receiverNamePrivate,
    required this.receiverPhonePrivate,
    required this.pickupAt,
    required this.deliveryDeadline,
    required this.offeredPricePaise,
    required this.status,
    required this.goods,
    required this.createdAt,
  });

  final String id;
  final String customerId;
  final String pickupCity;
  final String deliveryCity;
  final String pickupAddressPrivate;
  final String deliveryAddressPrivate;
  final String senderNamePrivate;
  final String senderPhonePrivate;
  final String receiverNamePrivate;
  final String receiverPhonePrivate;
  final DateTime pickupAt;
  final DateTime deliveryDeadline;
  final int offeredPricePaise;
  final RequestStatus status;
  final GoodsDetails goods;
  final DateTime createdAt;

  String get routeLabel => '$pickupCity → $deliveryCity';

  TransportRequest copyWith({RequestStatus? status}) {
    return TransportRequest(
      id: id,
      customerId: customerId,
      pickupCity: pickupCity,
      deliveryCity: deliveryCity,
      pickupAddressPrivate: pickupAddressPrivate,
      deliveryAddressPrivate: deliveryAddressPrivate,
      senderNamePrivate: senderNamePrivate,
      senderPhonePrivate: senderPhonePrivate,
      receiverNamePrivate: receiverNamePrivate,
      receiverPhonePrivate: receiverPhonePrivate,
      pickupAt: pickupAt,
      deliveryDeadline: deliveryDeadline,
      offeredPricePaise: offeredPricePaise,
      status: status ?? this.status,
      goods: goods,
      createdAt: createdAt,
    );
  }
}

/// Sanitized open load card exposed to verified drivers before booking confirmation.
/// Private street addresses and phone numbers are intentionally omitted.
class PublicLoadSummary {
  const PublicLoadSummary({
    required this.requestId,
    required this.pickupCity,
    required this.deliveryCity,
    required this.pickupAt,
    required this.deliveryDeadline,
    required this.offeredPricePaise,
    required this.goods,
    required this.createdAt,
  });

  final String requestId;
  final String pickupCity;
  final String deliveryCity;
  final DateTime pickupAt;
  final DateTime deliveryDeadline;
  final int offeredPricePaise;
  final GoodsDetails goods;
  final DateTime createdAt;

  String get routeLabel => '$pickupCity → $deliveryCity';
}

class OfferRevision {
  const OfferRevision({
    required this.id,
    required this.negotiationId,
    required this.requestId,
    required this.driverId,
    required this.senderId,
    required this.senderRole,
    required this.amountPaise,
    required this.revision,
    required this.status,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String negotiationId;
  final String requestId;
  final String driverId;
  final String senderId;
  final UserRole senderRole;
  final int amountPaise;
  final int revision;
  final NegotiationStatus status;
  final String note;
  final DateTime createdAt;
}

class NegotiationThread {
  const NegotiationThread({
    required this.id,
    required this.requestId,
    required this.driverId,
    required this.status,
    required this.currentAmountPaise,
    required this.lastActorRole,
    required this.revisions,
    required this.updatedAt,
  });

  final String id;
  final String requestId;
  final String driverId;
  final NegotiationStatus status;
  final int currentAmountPaise;
  final UserRole lastActorRole;
  final List<OfferRevision> revisions;
  final DateTime updatedAt;

  bool canAcceptBy(UserRole viewerRole) {
    if (status != NegotiationStatus.pending &&
        status != NegotiationStatus.countered) {
      return false;
    }
    return lastActorRole != viewerRole;
  }

  bool get isOpenForNegotiation =>
      status == NegotiationStatus.pending ||
      status == NegotiationStatus.countered ||
      status == NegotiationStatus.accepted;
}

class Booking {
  const Booking({
    required this.id,
    required this.requestId,
    required this.negotiationId,
    required this.customerId,
    required this.driverId,
    required this.vehicleId,
    required this.agreedAmountPaise,
    required this.confirmedAt,
    this.idempotencyKey,
  });

  final String id;
  final String requestId;
  final String negotiationId;
  final String customerId;
  final String driverId;
  final String vehicleId;
  final int agreedAmountPaise;
  final DateTime confirmedAt;
  final String? idempotencyKey;
}

class TrackingPoint {
  const TrackingPoint({
    required this.lat,
    required this.lng,
    required this.recordedAt,
    this.label,
  });

  final double lat;
  final double lng;
  final DateTime recordedAt;
  final String? label;
}

class Trip {
  const Trip({
    required this.id,
    required this.bookingId,
    required this.status,
    required this.updatedAt,
    this.driverArrivingAt,
    this.pickedUpAt,
    this.inTransitAt,
    this.deliveredAt,
    this.completedAt,
    this.cancelledAt,
    this.cancellationReason,
    this.proofPhotoLabel,
    this.proofOtpVerified = false,
    this.proofNotes,
    this.gpsSharingEnabled = false,
    this.trackingPoints = const [],
  });

  final String id;
  final String bookingId;
  final RequestStatus status;
  final DateTime updatedAt;
  final DateTime? driverArrivingAt;
  final DateTime? pickedUpAt;
  final DateTime? inTransitAt;
  final DateTime? deliveredAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final String? cancellationReason;
  final String? proofPhotoLabel;
  final bool proofOtpVerified;
  final String? proofNotes;
  final bool gpsSharingEnabled;
  final List<TrackingPoint> trackingPoints;

  Trip copyWith({
    RequestStatus? status,
    DateTime? updatedAt,
    DateTime? driverArrivingAt,
    DateTime? pickedUpAt,
    DateTime? inTransitAt,
    DateTime? deliveredAt,
    DateTime? completedAt,
    DateTime? cancelledAt,
    String? cancellationReason,
    String? proofPhotoLabel,
    bool? proofOtpVerified,
    String? proofNotes,
    bool? gpsSharingEnabled,
    List<TrackingPoint>? trackingPoints,
  }) {
    return Trip(
      id: id,
      bookingId: bookingId,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      driverArrivingAt: driverArrivingAt ?? this.driverArrivingAt,
      pickedUpAt: pickedUpAt ?? this.pickedUpAt,
      inTransitAt: inTransitAt ?? this.inTransitAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      completedAt: completedAt ?? this.completedAt,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      proofPhotoLabel: proofPhotoLabel ?? this.proofPhotoLabel,
      proofOtpVerified: proofOtpVerified ?? this.proofOtpVerified,
      proofNotes: proofNotes ?? this.proofNotes,
      gpsSharingEnabled: gpsSharingEnabled ?? this.gpsSharingEnabled,
      trackingPoints: trackingPoints ?? this.trackingPoints,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.threadKey, // negotiationId or bookingId
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String threadKey;
  final String senderId;
  final String senderName;
  final UserRole senderRole;
  final String body;
  final DateTime createdAt;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      userId: userId,
      title: title,
      body: body,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.bookingId,
    required this.customerId,
    required this.driverId,
    required this.agreedFarePaise,
    required this.paidAmountPaise,
    required this.refundAmountPaise,
    required this.status,
    required this.transactionReference,
    required this.platformFeePaise,
    required this.driverPayoutPaise,
    required this.invoiceNumber,
    required this.lrNumber,
    required this.createdAt,
    this.paidAt,
  });

  final String id;
  final String bookingId;
  final String customerId;
  final String driverId;
  final int agreedFarePaise;
  final int paidAmountPaise;
  final int refundAmountPaise;
  final PaymentStatus status;
  final String transactionReference;
  final int platformFeePaise;
  final int driverPayoutPaise;
  final String invoiceNumber;
  final String lrNumber;
  final DateTime createdAt;
  final DateTime? paidAt;
}

class DocumentRecord {
  const DocumentRecord({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.docType,
    required this.fileName,
    required this.status,
    required this.createdAt,
    this.rejectionReason,
  });

  final String id;
  final String ownerId;
  final String ownerName;
  final DocumentType docType;
  final String fileName;
  final DocumentStatus status;
  final DateTime createdAt;
  final String? rejectionReason;

  DocumentRecord copyWith({
    DocumentStatus? status,
    String? rejectionReason,
  }) {
    return DocumentRecord(
      id: id,
      ownerId: ownerId,
      ownerName: ownerName,
      docType: docType,
      fileName: fileName,
      status: status ?? this.status,
      createdAt: createdAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}

class ReviewRecord {
  const ReviewRecord({
    required this.id,
    required this.bookingId,
    required this.authorId,
    required this.targetUserId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String authorId;
  final String targetUserId;
  final int rating;
  final String comment;
  final DateTime createdAt;
}

class ComplaintRecord {
  const ComplaintRecord({
    required this.id,
    required this.reporterId,
    required this.reporterName,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
    this.bookingId,
    this.resolutionNotes,
  });

  final String id;
  final String reporterId;
  final String reporterName;
  final String category;
  final String description;
  final ComplaintStatus status;
  final DateTime createdAt;
  final String? bookingId;
  final String? resolutionNotes;

  ComplaintRecord copyWith({
    ComplaintStatus? status,
    String? resolutionNotes,
  }) {
    return ComplaintRecord(
      id: id,
      reporterId: reporterId,
      reporterName: reporterName,
      category: category,
      description: description,
      status: status ?? this.status,
      createdAt: createdAt,
      bookingId: bookingId,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
    );
  }
}

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.actorId,
    required this.actorRole,
    required this.action,
    required this.summary,
    required this.createdAt,
  });

  final String id;
  final String actorId;
  final UserRole actorRole;
  final String action;
  final String summary;
  final DateTime createdAt;
}

class LoadFilter {
  const LoadFilter({
    this.pickupQuery = '',
    this.deliveryQuery = '',
    this.vehicleType,
    this.minPricePaise,
    this.maxWeightTonnes,
    this.pickupDateOnly,
  });

  final String pickupQuery;
  final String deliveryQuery;
  final String? vehicleType;
  final int? minPricePaise;
  final double? maxWeightTonnes;
  final DateTime? pickupDateOnly;

  bool get isEmpty =>
      pickupQuery.isEmpty &&
      deliveryQuery.isEmpty &&
      (vehicleType == null || vehicleType!.isEmpty) &&
      minPricePaise == null &&
      maxWeightTonnes == null &&
      pickupDateOnly == null;
}

class CreateRequestInput {
  const CreateRequestInput({
    required this.pickupCity,
    required this.deliveryCity,
    required this.pickupAddressPrivate,
    required this.deliveryAddressPrivate,
    required this.senderNamePrivate,
    required this.senderPhonePrivate,
    required this.receiverNamePrivate,
    required this.receiverPhonePrivate,
    required this.pickupAt,
    required this.deliveryDeadline,
    required this.offeredPricePaise,
    required this.goods,
  });

  final String pickupCity;
  final String deliveryCity;
  final String pickupAddressPrivate;
  final String deliveryAddressPrivate;
  final String senderNamePrivate;
  final String senderPhonePrivate;
  final String receiverNamePrivate;
  final String receiverPhonePrivate;
  final DateTime pickupAt;
  final DateTime deliveryDeadline;
  final int offeredPricePaise;
  final GoodsDetails goods;
}
