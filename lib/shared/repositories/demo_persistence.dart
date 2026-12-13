import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';

/// Serializes and restores sandbox marketplace state to [SharedPreferences] so
/// requests, offers, bookings, trips, payments, and chats persist across app restarts.
class DemoStateSnapshot {
  const DemoStateSnapshot({
    required this.currentUserId,
    required this.localeCode,
    required this.idCounter,
    required this.profiles,
    required this.drivers,
    required this.vehicles,
    required this.requests,
    required this.negotiations,
    required this.bookings,
    required this.trips,
    required this.messages,
    required this.notifications,
    required this.payments,
    required this.documents,
    required this.reviews,
    required this.complaints,
    required this.auditLogs,
    required this.idempotencyToBookingId,
  });

  static const String storageKey = 'transport_marketplace_state_v1';

  final String? currentUserId;
  final String localeCode;
  final int idCounter;
  final Map<String, UserProfile> profiles;
  final Map<String, DriverProfile> drivers;
  final Map<String, Vehicle> vehicles;
  final Map<String, TransportRequest> requests;
  final Map<String, NegotiationThread> negotiations;
  final Map<String, Booking> bookings;
  final Map<String, Trip> trips;
  final Map<String, List<ChatMessage>> messages;
  final List<AppNotification> notifications;
  final Map<String, PaymentRecord> payments;
  final Map<String, DocumentRecord> documents;
  final Map<String, ReviewRecord> reviews;
  final Map<String, ComplaintRecord> complaints;
  final List<AuditLogEntry> auditLogs;
  final Map<String, String> idempotencyToBookingId;

  static Future<void> save(DemoStateSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(snapshot.toJson()));
  }

  static Future<DemoStateSnapshot?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return DemoStateSnapshot.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }

  Map<String, dynamic> toJson() => {
        'currentUserId': currentUserId,
        'localeCode': localeCode,
        'idCounter': idCounter,
        'profiles': profiles.map((k, v) => MapEntry(k, _profileToJson(v))),
        'drivers': drivers.map((k, v) => MapEntry(k, _driverToJson(v))),
        'vehicles': vehicles.map((k, v) => MapEntry(k, _vehicleToJson(v))),
        'requests': requests.map((k, v) => MapEntry(k, _requestToJson(v))),
        'negotiations':
            negotiations.map((k, v) => MapEntry(k, _negotiationToJson(v))),
        'bookings': bookings.map((k, v) => MapEntry(k, _bookingToJson(v))),
        'trips': trips.map((k, v) => MapEntry(k, _tripToJson(v))),
        'messages': messages.map(
          (k, v) => MapEntry(k, v.map(_messageToJson).toList()),
        ),
        'notifications': notifications.map(_notificationToJson).toList(),
        'payments': payments.map((k, v) => MapEntry(k, _paymentToJson(v))),
        'documents': documents.map((k, v) => MapEntry(k, _documentToJson(v))),
        'reviews': reviews.map((k, v) => MapEntry(k, _reviewToJson(v))),
        'complaints': complaints.map((k, v) => MapEntry(k, _complaintToJson(v))),
        'auditLogs': auditLogs.map(_auditToJson).toList(),
        'idempotencyToBookingId': idempotencyToBookingId,
      };

  factory DemoStateSnapshot.fromJson(Map<String, dynamic> j) {
    return DemoStateSnapshot(
      currentUserId: j['currentUserId'] as String?,
      localeCode: j['localeCode'] as String? ?? 'en',
      idCounter: j['idCounter'] as int? ?? 100,
      profiles: (j['profiles'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _profileFromJson(v as Map<String, dynamic>)),
      ),
      drivers: (j['drivers'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _driverFromJson(v as Map<String, dynamic>)),
      ),
      vehicles: (j['vehicles'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _vehicleFromJson(v as Map<String, dynamic>)),
      ),
      requests: (j['requests'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _requestFromJson(v as Map<String, dynamic>)),
      ),
      negotiations: (j['negotiations'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _negotiationFromJson(v as Map<String, dynamic>)),
      ),
      bookings: (j['bookings'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _bookingFromJson(v as Map<String, dynamic>)),
      ),
      trips: (j['trips'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _tripFromJson(v as Map<String, dynamic>)),
      ),
      messages: (j['messages'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(
          k,
          (v as List<dynamic>)
              .map((m) => _messageFromJson(m as Map<String, dynamic>))
              .toList(),
        ),
      ),
      notifications: (j['notifications'] as List<dynamic>)
          .map((n) => _notificationFromJson(n as Map<String, dynamic>))
          .toList(),
      payments: (j['payments'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _paymentFromJson(v as Map<String, dynamic>)),
      ),
      documents: (j['documents'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _documentFromJson(v as Map<String, dynamic>)),
      ),
      reviews: (j['reviews'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _reviewFromJson(v as Map<String, dynamic>)),
      ),
      complaints: (j['complaints'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _complaintFromJson(v as Map<String, dynamic>)),
      ),
      auditLogs: (j['auditLogs'] as List<dynamic>)
          .map((a) => _auditFromJson(a as Map<String, dynamic>))
          .toList(),
      idempotencyToBookingId:
          Map<String, String>.from(j['idempotencyToBookingId'] as Map),
    );
  }
}

Map<String, dynamic> _profileToJson(UserProfile p) => {
      'userId': p.userId,
      'role': p.role.name,
      'status': p.status.name,
      'fullName': p.fullName,
      'phone': p.phone,
      'city': p.city,
      'preferredLanguage': p.preferredLanguage,
      'suspensionReason': p.suspensionReason,
    };

UserProfile _profileFromJson(Map<String, dynamic> j) => UserProfile(
      userId: j['userId'] as String,
      role: UserRole.values.byName(j['role'] as String),
      status: AccountStatus.values.byName(j['status'] as String),
      fullName: j['fullName'] as String,
      phone: j['phone'] as String,
      city: j['city'] as String,
      preferredLanguage: j['preferredLanguage'] as String,
      suspensionReason: j['suspensionReason'] as String?,
    );

Map<String, dynamic> _driverToJson(DriverProfile d) => {
      'userId': d.userId,
      'verificationStatus': d.verificationStatus.name,
      'isOnline': d.isOnline,
      'licenceNumber': d.licenceNumber,
      'ratingAvg': d.ratingAvg,
      'completedTrips': d.completedTrips,
      'rejectionReason': d.rejectionReason,
    };

DriverProfile _driverFromJson(Map<String, dynamic> j) => DriverProfile(
      userId: j['userId'] as String,
      verificationStatus:
          VerificationStatus.values.byName(j['verificationStatus'] as String),
      isOnline: j['isOnline'] as bool,
      licenceNumber: j['licenceNumber'] as String,
      ratingAvg: (j['ratingAvg'] as num).toDouble(),
      completedTrips: j['completedTrips'] as int,
      rejectionReason: j['rejectionReason'] as String?,
    );

Map<String, dynamic> _vehicleToJson(Vehicle v) => {
      'id': v.id,
      'driverId': v.driverId,
      'registrationNumber': v.registrationNumber,
      'vehicleType': v.vehicleType,
      'capacityTonnes': v.capacityTonnes,
      'verificationStatus': v.verificationStatus.name,
      'rcDocName': v.rcDocName,
      'insuranceDocName': v.insuranceDocName,
      'permitDocName': v.permitDocName,
    };

Vehicle _vehicleFromJson(Map<String, dynamic> j) => Vehicle(
      id: j['id'] as String,
      driverId: j['driverId'] as String,
      registrationNumber: j['registrationNumber'] as String,
      vehicleType: j['vehicleType'] as String,
      capacityTonnes: (j['capacityTonnes'] as num).toDouble(),
      verificationStatus:
          VerificationStatus.values.byName(j['verificationStatus'] as String),
      rcDocName: j['rcDocName'] as String?,
      insuranceDocName: j['insuranceDocName'] as String?,
      permitDocName: j['permitDocName'] as String?,
    );

Map<String, dynamic> _goodsToJson(GoodsDetails g) => {
      'goodsType': g.goodsType,
      'description': g.description,
      'weightValue': g.weightValue,
      'weightUnit': g.weightUnit,
      'quantity': g.quantity,
      'dimensionsText': g.dimensionsText,
      'vehicleTypeRequired': g.vehicleTypeRequired,
      'loadingUnloadingNeeded': g.loadingUnloadingNeeded,
      'handlingInstructions': g.handlingInstructions,
      'photoLabels': g.photoLabels,
    };

GoodsDetails _goodsFromJson(Map<String, dynamic> j) => GoodsDetails(
      goodsType: j['goodsType'] as String,
      description: j['description'] as String,
      weightValue: (j['weightValue'] as num).toDouble(),
      weightUnit: j['weightUnit'] as String,
      quantity: j['quantity'] as int,
      dimensionsText: j['dimensionsText'] as String,
      vehicleTypeRequired: j['vehicleTypeRequired'] as String,
      loadingUnloadingNeeded: j['loadingUnloadingNeeded'] as bool,
      handlingInstructions: j['handlingInstructions'] as String,
      photoLabels: List<String>.from(j['photoLabels'] as List),
    );

Map<String, dynamic> _requestToJson(TransportRequest r) => {
      'id': r.id,
      'customerId': r.customerId,
      'pickupCity': r.pickupCity,
      'deliveryCity': r.deliveryCity,
      'pickupAddressPrivate': r.pickupAddressPrivate,
      'deliveryAddressPrivate': r.deliveryAddressPrivate,
      'senderNamePrivate': r.senderNamePrivate,
      'senderPhonePrivate': r.senderPhonePrivate,
      'receiverNamePrivate': r.receiverNamePrivate,
      'receiverPhonePrivate': r.receiverPhonePrivate,
      'pickupAt': r.pickupAt.toIso8601String(),
      'deliveryDeadline': r.deliveryDeadline.toIso8601String(),
      'offeredPricePaise': r.offeredPricePaise,
      'status': r.status.name,
      'goods': _goodsToJson(r.goods),
      'createdAt': r.createdAt.toIso8601String(),
    };

TransportRequest _requestFromJson(Map<String, dynamic> j) => TransportRequest(
      id: j['id'] as String,
      customerId: j['customerId'] as String,
      pickupCity: j['pickupCity'] as String,
      deliveryCity: j['deliveryCity'] as String,
      pickupAddressPrivate: j['pickupAddressPrivate'] as String,
      deliveryAddressPrivate: j['deliveryAddressPrivate'] as String,
      senderNamePrivate: j['senderNamePrivate'] as String,
      senderPhonePrivate: j['senderPhonePrivate'] as String,
      receiverNamePrivate: j['receiverNamePrivate'] as String,
      receiverPhonePrivate: j['receiverPhonePrivate'] as String,
      pickupAt: DateTime.parse(j['pickupAt'] as String),
      deliveryDeadline: DateTime.parse(j['deliveryDeadline'] as String),
      offeredPricePaise: j['offeredPricePaise'] as int,
      status: RequestStatus.values.byName(j['status'] as String),
      goods: _goodsFromJson(j['goods'] as Map<String, dynamic>),
      createdAt: DateTime.parse(j['createdAt'] as String),
    );

Map<String, dynamic> _revisionToJson(OfferRevision o) => {
      'id': o.id,
      'negotiationId': o.negotiationId,
      'requestId': o.requestId,
      'driverId': o.driverId,
      'senderId': o.senderId,
      'senderRole': o.senderRole.name,
      'amountPaise': o.amountPaise,
      'revision': o.revision,
      'status': o.status.name,
      'note': o.note,
      'createdAt': o.createdAt.toIso8601String(),
    };

OfferRevision _revisionFromJson(Map<String, dynamic> j) => OfferRevision(
      id: j['id'] as String,
      negotiationId: j['negotiationId'] as String,
      requestId: j['requestId'] as String,
      driverId: j['driverId'] as String,
      senderId: j['senderId'] as String,
      senderRole: UserRole.values.byName(j['senderRole'] as String),
      amountPaise: j['amountPaise'] as int,
      revision: j['revision'] as int,
      status: NegotiationStatus.values.byName(j['status'] as String),
      note: j['note'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );

Map<String, dynamic> _negotiationToJson(NegotiationThread n) => {
      'id': n.id,
      'requestId': n.requestId,
      'driverId': n.driverId,
      'status': n.status.name,
      'currentAmountPaise': n.currentAmountPaise,
      'lastActorRole': n.lastActorRole.name,
      'revisions': n.revisions.map(_revisionToJson).toList(),
      'updatedAt': n.updatedAt.toIso8601String(),
    };

NegotiationThread _negotiationFromJson(Map<String, dynamic> j) =>
    NegotiationThread(
      id: j['id'] as String,
      requestId: j['requestId'] as String,
      driverId: j['driverId'] as String,
      status: NegotiationStatus.values.byName(j['status'] as String),
      currentAmountPaise: j['currentAmountPaise'] as int,
      lastActorRole: UserRole.values.byName(j['lastActorRole'] as String),
      revisions: (j['revisions'] as List<dynamic>)
          .map((r) => _revisionFromJson(r as Map<String, dynamic>))
          .toList(),
      updatedAt: DateTime.parse(j['updatedAt'] as String),
    );

Map<String, dynamic> _bookingToJson(Booking b) => {
      'id': b.id,
      'requestId': b.requestId,
      'negotiationId': b.negotiationId,
      'customerId': b.customerId,
      'driverId': b.driverId,
      'vehicleId': b.vehicleId,
      'agreedAmountPaise': b.agreedAmountPaise,
      'confirmedAt': b.confirmedAt.toIso8601String(),
      'idempotencyKey': b.idempotencyKey,
    };

Booking _bookingFromJson(Map<String, dynamic> j) => Booking(
      id: j['id'] as String,
      requestId: j['requestId'] as String,
      negotiationId: j['negotiationId'] as String,
      customerId: j['customerId'] as String,
      driverId: j['driverId'] as String,
      vehicleId: j['vehicleId'] as String,
      agreedAmountPaise: j['agreedAmountPaise'] as int,
      confirmedAt: DateTime.parse(j['confirmedAt'] as String),
      idempotencyKey: j['idempotencyKey'] as String?,
    );

Map<String, dynamic> _tripToJson(Trip t) => {
      'id': t.id,
      'bookingId': t.bookingId,
      'status': t.status.name,
      'updatedAt': t.updatedAt.toIso8601String(),
      'driverArrivingAt': t.driverArrivingAt?.toIso8601String(),
      'pickedUpAt': t.pickedUpAt?.toIso8601String(),
      'inTransitAt': t.inTransitAt?.toIso8601String(),
      'deliveredAt': t.deliveredAt?.toIso8601String(),
      'completedAt': t.completedAt?.toIso8601String(),
      'cancelledAt': t.cancelledAt?.toIso8601String(),
      'cancellationReason': t.cancellationReason,
      'proofPhotoLabel': t.proofPhotoLabel,
      'proofOtpVerified': t.proofOtpVerified,
      'proofNotes': t.proofNotes,
      'gpsSharingEnabled': t.gpsSharingEnabled,
      'trackingPoints': t.trackingPoints
          .map((pt) => {
                'lat': pt.lat,
                'lng': pt.lng,
                'recordedAt': pt.recordedAt.toIso8601String(),
                'label': pt.label,
              })
          .toList(),
    };

Trip _tripFromJson(Map<String, dynamic> j) => Trip(
      id: j['id'] as String,
      bookingId: j['bookingId'] as String,
      status: RequestStatus.values.byName(j['status'] as String),
      updatedAt: DateTime.parse(j['updatedAt'] as String),
      driverArrivingAt: j['driverArrivingAt'] != null
          ? DateTime.parse(j['driverArrivingAt'] as String)
          : null,
      pickedUpAt: j['pickedUpAt'] != null
          ? DateTime.parse(j['pickedUpAt'] as String)
          : null,
      inTransitAt: j['inTransitAt'] != null
          ? DateTime.parse(j['inTransitAt'] as String)
          : null,
      deliveredAt: j['deliveredAt'] != null
          ? DateTime.parse(j['deliveredAt'] as String)
          : null,
      completedAt: j['completedAt'] != null
          ? DateTime.parse(j['completedAt'] as String)
          : null,
      cancelledAt: j['cancelledAt'] != null
          ? DateTime.parse(j['cancelledAt'] as String)
          : null,
      cancellationReason: j['cancellationReason'] as String?,
      proofPhotoLabel: j['proofPhotoLabel'] as String?,
      proofOtpVerified: j['proofOtpVerified'] as bool? ?? false,
      proofNotes: j['proofNotes'] as String?,
      gpsSharingEnabled: j['gpsSharingEnabled'] as bool? ?? false,
      trackingPoints: (j['trackingPoints'] as List<dynamic>)
          .map(
            (pt) => TrackingPoint(
              lat: (pt['lat'] as num).toDouble(),
              lng: (pt['lng'] as num).toDouble(),
              recordedAt: DateTime.parse(pt['recordedAt'] as String),
              label: pt['label'] as String?,
            ),
          )
          .toList(),
    );

Map<String, dynamic> _messageToJson(ChatMessage m) => {
      'id': m.id,
      'threadKey': m.threadKey,
      'senderId': m.senderId,
      'senderName': m.senderName,
      'senderRole': m.senderRole.name,
      'body': m.body,
      'createdAt': m.createdAt.toIso8601String(),
    };

ChatMessage _messageFromJson(Map<String, dynamic> j) => ChatMessage(
      id: j['id'] as String,
      threadKey: j['threadKey'] as String,
      senderId: j['senderId'] as String,
      senderName: j['senderName'] as String,
      senderRole: UserRole.values.byName(j['senderRole'] as String),
      body: j['body'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );

Map<String, dynamic> _notificationToJson(AppNotification n) => {
      'id': n.id,
      'userId': n.userId,
      'title': n.title,
      'body': n.body,
      'isRead': n.isRead,
      'createdAt': n.createdAt.toIso8601String(),
    };

AppNotification _notificationFromJson(Map<String, dynamic> j) => AppNotification(
      id: j['id'] as String,
      userId: j['userId'] as String,
      title: j['title'] as String,
      body: j['body'] as String,
      isRead: j['isRead'] as bool,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );

Map<String, dynamic> _paymentToJson(PaymentRecord p) => {
      'id': p.id,
      'bookingId': p.bookingId,
      'customerId': p.customerId,
      'driverId': p.driverId,
      'agreedFarePaise': p.agreedFarePaise,
      'paidAmountPaise': p.paidAmountPaise,
      'refundAmountPaise': p.refundAmountPaise,
      'status': p.status.name,
      'transactionReference': p.transactionReference,
      'platformFeePaise': p.platformFeePaise,
      'driverPayoutPaise': p.driverPayoutPaise,
      'invoiceNumber': p.invoiceNumber,
      'lrNumber': p.lrNumber,
      'createdAt': p.createdAt.toIso8601String(),
      'paidAt': p.paidAt?.toIso8601String(),
    };

PaymentRecord _paymentFromJson(Map<String, dynamic> j) => PaymentRecord(
      id: j['id'] as String,
      bookingId: j['bookingId'] as String,
      customerId: j['customerId'] as String,
      driverId: j['driverId'] as String,
      agreedFarePaise: j['agreedFarePaise'] as int,
      paidAmountPaise: j['paidAmountPaise'] as int,
      refundAmountPaise: j['refundAmountPaise'] as int,
      status: PaymentStatus.values.byName(j['status'] as String),
      transactionReference: j['transactionReference'] as String,
      platformFeePaise: j['platformFeePaise'] as int,
      driverPayoutPaise: j['driverPayoutPaise'] as int,
      invoiceNumber: j['invoiceNumber'] as String,
      lrNumber: j['lrNumber'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      paidAt:
          j['paidAt'] != null ? DateTime.parse(j['paidAt'] as String) : null,
    );

Map<String, dynamic> _documentToJson(DocumentRecord d) => {
      'id': d.id,
      'ownerId': d.ownerId,
      'ownerName': d.ownerName,
      'docType': d.docType.name,
      'fileName': d.fileName,
      'status': d.status.name,
      'createdAt': d.createdAt.toIso8601String(),
      'rejectionReason': d.rejectionReason,
    };

DocumentRecord _documentFromJson(Map<String, dynamic> j) => DocumentRecord(
      id: j['id'] as String,
      ownerId: j['ownerId'] as String,
      ownerName: j['ownerName'] as String,
      docType: DocumentType.values.byName(j['docType'] as String),
      fileName: j['fileName'] as String,
      status: DocumentStatus.values.byName(j['status'] as String),
      createdAt: DateTime.parse(j['createdAt'] as String),
      rejectionReason: j['rejectionReason'] as String?,
    );

Map<String, dynamic> _reviewToJson(ReviewRecord r) => {
      'id': r.id,
      'bookingId': r.bookingId,
      'authorId': r.authorId,
      'targetUserId': r.targetUserId,
      'rating': r.rating,
      'comment': r.comment,
      'createdAt': r.createdAt.toIso8601String(),
    };

ReviewRecord _reviewFromJson(Map<String, dynamic> j) => ReviewRecord(
      id: j['id'] as String,
      bookingId: j['bookingId'] as String,
      authorId: j['authorId'] as String,
      targetUserId: j['targetUserId'] as String,
      rating: j['rating'] as int,
      comment: j['comment'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );

Map<String, dynamic> _complaintToJson(ComplaintRecord c) => {
      'id': c.id,
      'reporterId': c.reporterId,
      'reporterName': c.reporterName,
      'category': c.category,
      'description': c.description,
      'status': c.status.name,
      'createdAt': c.createdAt.toIso8601String(),
      'bookingId': c.bookingId,
      'resolutionNotes': c.resolutionNotes,
    };

ComplaintRecord _complaintFromJson(Map<String, dynamic> j) => ComplaintRecord(
      id: j['id'] as String,
      reporterId: j['reporterId'] as String,
      reporterName: j['reporterName'] as String,
      category: j['category'] as String,
      description: j['description'] as String,
      status: ComplaintStatus.values.byName(j['status'] as String),
      createdAt: DateTime.parse(j['createdAt'] as String),
      bookingId: j['bookingId'] as String?,
      resolutionNotes: j['resolutionNotes'] as String?,
    );

Map<String, dynamic> _auditToJson(AuditLogEntry a) => {
      'id': a.id,
      'actorId': a.actorId,
      'actorRole': a.actorRole.name,
      'action': a.action,
      'summary': a.summary,
      'createdAt': a.createdAt.toIso8601String(),
    };

AuditLogEntry _auditFromJson(Map<String, dynamic> j) => AuditLogEntry(
      id: j['id'] as String,
      actorId: j['actorId'] as String,
      actorRole: UserRole.values.byName(j['actorRole'] as String),
      action: j['action'] as String,
      summary: j['summary'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );
