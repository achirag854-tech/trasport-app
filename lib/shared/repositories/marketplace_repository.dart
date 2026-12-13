import 'package:flutter/foundation.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';

class MarketplaceException implements Exception {
  const MarketplaceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Abstract repository powering all role dashboards and enforcing marketplace
/// business rules, permissions, and state transitions.
abstract class MarketplaceRepository extends ChangeNotifier {
  UserProfile? get currentUser;
  String get localeCode;
  bool get isLiveBackend;

  // Localization
  void setLocaleCode(String code);

  // Auth & Role provisioning (No public admin registration!)
  Future<UserProfile> signInDemoAccount(String userId);
  Future<UserProfile> signInWithCredentials({
    required String phoneOrEmail,
    required String password,
  });
  Future<UserProfile> registerPublicUser({
    required String fullName,
    required String phone,
    required String city,
    required UserRole role, // customer or driver only
    String? licenceNumber,
    String? vehicleRegNumber,
    String? vehicleType,
    double? capacityTonnes,
  });
  Future<void> signOut();
  Future<void> requestAccountDeletion();
  Future<void> resetLocalSandbox();

  // Queries scoped by role & authorization
  UserProfile? getProfile(String userId);
  DriverProfile? getDriverProfile(String driverId);
  Vehicle? getPrimaryVehicleForDriver(String driverId);
  List<Vehicle> getVehiclesForDriver(String driverId);

  List<TransportRequest> getCustomerRequests(String customerId);
  TransportRequest? getRequestAuthorized(String requestId);
  List<PublicLoadSummary> getOpenLoadsForDriver({LoadFilter filter = const LoadFilter()});

  List<NegotiationThread> getNegotiationsForRequest(String requestId);
  List<NegotiationThread> getNegotiationsForDriver(String driverId);
  NegotiationThread? getNegotiation(String negotiationId);

  Booking? getBookingForRequest(String requestId);
  Booking? getBookingById(String bookingId);
  List<Booking> getBookingsForCurrentUser();
  Trip? getTripForBooking(String bookingId);

  List<ChatMessage> getMessages(String threadKey);
  List<AppNotification> getNotificationsForCurrentUser();
  int get unreadNotificationCount;
  Future<void> markAllNotificationsRead();

  List<PaymentRecord> getPaymentsForCurrentUser();
  PaymentRecord? getPaymentForBooking(String bookingId);
  ReviewRecord? getReviewForBooking(String bookingId);

  // Customer actions
  Future<TransportRequest> createTransportRequest(CreateRequestInput input);
  Future<Booking> confirmDriverBooking({
    required String requestId,
    required String negotiationId,
    required String idempotencyKey,
  });
  Future<void> cancelBookingOrRequest({
    required String requestId,
    required String reason,
  });
  Future<PaymentRecord> payForBooking({
    required String bookingId,
    required String transactionReference,
  });
  Future<ReviewRecord> submitReview({
    required String bookingId,
    required int rating,
    required String comment,
  });

  // Driver actions
  Future<void> toggleDriverOnline(bool isOnline);
  Future<void> submitDriverVerificationDocs({
    required String licenceNumber,
    required String registrationNumber,
    required String vehicleType,
    required double capacityTonnes,
    required String rcDocName,
    required String insuranceDocName,
    required String permitDocName,
  });
  Future<NegotiationThread> acceptInitialPrice(String requestId);
  Future<NegotiationThread> submitOfferOrCounter({
    required String requestId,
    required String driverId,
    required int amountPaise,
    String note = '',
  });
  Future<NegotiationThread> acceptLatestOffer(String negotiationId);
  Future<NegotiationThread> declineNegotiation(String negotiationId);

  Future<Trip> advanceTripStatus({
    required String tripId,
    required RequestStatus nextStatus,
    String? notes,
    String? proofPhotoLabel,
    bool proofOtpVerified = false,
  });
  Future<void> setTripGpsSharing({
    required String tripId,
    required bool enabled,
  });
  Future<void> recordTrackingPing({
    required String tripId,
    required double lat,
    required double lng,
    String? label,
  });

  // Shared messaging & support
  Future<ChatMessage> sendChatMessage({
    required String threadKey,
    required String body,
  });
  Future<ComplaintRecord> fileComplaint({
    String? bookingId,
    required String category,
    required String description,
  });

  // Admin-only actions & monitoring
  List<UserProfile> getAllUsersForAdmin();
  List<DriverProfile> getAllDriversForAdmin();
  List<DocumentRecord> getVerificationQueueForAdmin();
  List<TransportRequest> getAllRequestsForAdmin();
  List<Booking> getAllBookingsForAdmin();
  List<PaymentRecord> getAllPaymentsForAdmin();
  List<ComplaintRecord> getComplaintsForAdmin();
  List<AuditLogEntry> getAuditLogsForAdmin();

  Future<void> adminReviewDriverVerification({
    required String driverId,
    required bool approve,
    String? reason,
  });
  Future<void> adminReviewDocument({
    required String documentId,
    required bool approve,
    String? reason,
  });
  Future<void> adminSetUserSuspension({
    required String userId,
    required bool suspend,
    required String reason,
  });
  Future<void> adminResolveComplaint({
    required String complaintId,
    required ComplaintStatus status,
    required String resolutionNotes,
  });
}
