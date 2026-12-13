import 'package:chiragtimepass/core/config/app_config.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/demo_persistence.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

/// In-memory transactional repository that enforces every server-side rule
/// from the specification (role permissions, verification gating, atomic booking
/// lock, idempotency, stale-offer rejection, sanitized load cards, integer paise
/// commissions, and audit logs).
class DemoMarketplaceRepository extends MarketplaceRepository {
  DemoMarketplaceRepository({
    bool seedInitialData = true,
    this.enableLocalPersistence = false,
  }) {
    if (seedInitialData) {
      _seed();
    }
  }

  final bool enableLocalPersistence;

  UserProfile? _currentUser;
  String _localeCode = 'en';
  int _idCounter = 100;

  final Map<String, UserProfile> _profiles = {};
  final Map<String, DriverProfile> _drivers = {};
  final Map<String, Vehicle> _vehicles = {};
  final Map<String, TransportRequest> _requests = {};
  final Map<String, NegotiationThread> _negotiations = {};
  final Map<String, Booking> _bookings = {};
  final Map<String, Trip> _trips = {};
  final Map<String, List<ChatMessage>> _messages = {};
  final List<AppNotification> _notifications = [];
  final Map<String, PaymentRecord> _payments = {};
  final Map<String, DocumentRecord> _documents = {};
  final Map<String, ReviewRecord> _reviews = {};
  final Map<String, ComplaintRecord> _complaints = {};
  final List<AuditLogEntry> _auditLogs = [];
  final Map<String, String> _idempotencyToBookingId = {};

  String _nextId(String prefix) {
    _idCounter += 1;
    return '$prefix-$_idCounter';
  }

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  String get localeCode => _localeCode;

  @override
  bool get isLiveBackend => false;

  void _emitAndPersist() {
    notifyListeners();
    if (enableLocalPersistence) {
      DemoStateSnapshot.save(
        DemoStateSnapshot(
          currentUserId: _currentUser?.userId,
          localeCode: _localeCode,
          idCounter: _idCounter,
          profiles: Map.unmodifiable(_profiles),
          drivers: Map.unmodifiable(_drivers),
          vehicles: Map.unmodifiable(_vehicles),
          requests: Map.unmodifiable(_requests),
          negotiations: Map.unmodifiable(_negotiations),
          bookings: Map.unmodifiable(_bookings),
          trips: Map.unmodifiable(_trips),
          messages: Map.unmodifiable(_messages),
          notifications: List.unmodifiable(_notifications),
          payments: Map.unmodifiable(_payments),
          documents: Map.unmodifiable(_documents),
          reviews: Map.unmodifiable(_reviews),
          complaints: Map.unmodifiable(_complaints),
          auditLogs: List.unmodifiable(_auditLogs),
          idempotencyToBookingId: Map.unmodifiable(_idempotencyToBookingId),
        ),
      );
    }
  }

  Future<void> restoreFromLocalStorage() async {
    if (!enableLocalPersistence) return;
    final snap = await DemoStateSnapshot.load();
    if (snap == null) return;
    _localeCode = snap.localeCode;
    _idCounter = snap.idCounter;
    _profiles
      ..clear()
      ..addAll(snap.profiles);
    _drivers
      ..clear()
      ..addAll(snap.drivers);
    _vehicles
      ..clear()
      ..addAll(snap.vehicles);
    _requests
      ..clear()
      ..addAll(snap.requests);
    _negotiations
      ..clear()
      ..addAll(snap.negotiations);
    _bookings
      ..clear()
      ..addAll(snap.bookings);
    _trips
      ..clear()
      ..addAll(snap.trips);
    _messages
      ..clear()
      ..addAll(snap.messages);
    _notifications
      ..clear()
      ..addAll(snap.notifications);
    _payments
      ..clear()
      ..addAll(snap.payments);
    _documents
      ..clear()
      ..addAll(snap.documents);
    _reviews
      ..clear()
      ..addAll(snap.reviews);
    _complaints
      ..clear()
      ..addAll(snap.complaints);
    _auditLogs
      ..clear()
      ..addAll(snap.auditLogs);
    _idempotencyToBookingId
      ..clear()
      ..addAll(snap.idempotencyToBookingId);
    _currentUser =
        snap.currentUserId != null ? _profiles[snap.currentUserId] : null;
    notifyListeners();
  }

  @override
  Future<void> resetLocalSandbox() async {
    _currentUser = null;
    _localeCode = 'en';
    _idCounter = 100;
    _profiles.clear();
    _drivers.clear();
    _vehicles.clear();
    _requests.clear();
    _negotiations.clear();
    _bookings.clear();
    _trips.clear();
    _messages.clear();
    _notifications.clear();
    _payments.clear();
    _documents.clear();
    _reviews.clear();
    _complaints.clear();
    _auditLogs.clear();
    _idempotencyToBookingId.clear();
    _seed();
    if (enableLocalPersistence) {
      await DemoStateSnapshot.clear();
    }
    notifyListeners();
  }

  @override
  void setLocaleCode(String code) {
    if (!{'en', 'hi', 'gu'}.contains(code)) return;
    _localeCode = code;
    if (_currentUser != null) {
      final updated = _currentUser!.copyWith(preferredLanguage: code);
      _profiles[updated.userId] = updated;
      _currentUser = updated;
    }
    _emitAndPersist();
  }

  void _requireActiveUser() {
    if (_currentUser == null) {
      throw const MarketplaceException('Please sign in to continue.');
    }
    if (_currentUser!.status == AccountStatus.suspended) {
      throw const MarketplaceException(
        'Your account is suspended. Contact support for assistance.',
      );
    }
    if (_currentUser!.status == AccountStatus.deleted) {
      throw const MarketplaceException('This account has been deleted.');
    }
  }

  void _requireRole(UserRole role) {
    _requireActiveUser();
    if (_currentUser!.role != role) {
      throw MarketplaceException(
        'Unauthorized: ${role.name} access required.',
      );
    }
  }

  DriverProfile _requireVerifiedDriver() {
    _requireRole(UserRole.driver);
    final d = _drivers[_currentUser!.userId];
    if (d == null || !d.isVerified) {
      throw const MarketplaceException(
        'Your driver profile is awaiting admin verification.',
      );
    }
    return d;
  }

  void _pushNotification(String userId, String title, String body) {
    _notifications.insert(
      0,
      AppNotification(
        id: _nextId('notif'),
        userId: userId,
        title: title,
        body: body,
        isRead: false,
        createdAt: DateTime.now(),
      ),
    );
  }

  void _recordAudit(String action, String summary) {
    final user = _currentUser;
    _auditLogs.insert(
      0,
      AuditLogEntry(
        id: _nextId('audit'),
        actorId: user?.userId ?? 'system',
        actorRole: user?.role ?? UserRole.admin,
        action: action,
        summary: summary,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<UserProfile> signInDemoAccount(String userId) async {
    final profile = _profiles[userId];
    if (profile == null) {
      throw const MarketplaceException('Demo account not found.');
    }
    if (profile.status == AccountStatus.deleted) {
      throw const MarketplaceException('This account has been deleted.');
    }
    _currentUser = profile;
    _localeCode = profile.preferredLanguage;
    _emitAndPersist();
    return profile;
  }

  @override
  Future<UserProfile> signInWithCredentials({
    required String phoneOrEmail,
    required String password,
  }) async {
    final normalized = phoneOrEmail.trim().toLowerCase();
    for (final profile in _profiles.values) {
      if (profile.phone.replaceAll(' ', '').toLowerCase() ==
              normalized.replaceAll(' ', '') ||
          profile.fullName.toLowerCase() == normalized) {
        if (profile.status == AccountStatus.deleted) {
          throw const MarketplaceException('This account has been deleted.');
        }
        _currentUser = profile;
        _localeCode = profile.preferredLanguage;
        _emitAndPersist();
        return profile;
      }
    }
    throw const MarketplaceException(
      'Invalid credentials. Use a seeded demo account or create a new account.',
    );
  }

  @override
  Future<UserProfile> registerPublicUser({
    required String fullName,
    required String phone,
    required String city,
    required UserRole role,
    String? licenceNumber,
    String? vehicleRegNumber,
    String? vehicleType,
    double? capacityTonnes,
  }) async {
    // Specification Section 2: No public admin registration.
    if (role == UserRole.admin) {
      throw const MarketplaceException(
        'Admin accounts cannot be publicly registered.',
      );
    }
    if (fullName.trim().isEmpty || phone.trim().length < 8 || city.trim().isEmpty) {
      throw const MarketplaceException('Please fill name, valid phone, and city.');
    }

    final userId = _nextId(role == UserRole.customer ? 'cust' : 'drv');
    final profile = UserProfile(
      userId: userId,
      role: role,
      status: AccountStatus.active,
      fullName: fullName.trim(),
      phone: phone.trim(),
      city: city.trim(),
      preferredLanguage: _localeCode,
    );
    _profiles[userId] = profile;

    if (role == UserRole.driver) {
      _drivers[userId] = DriverProfile(
        userId: userId,
        verificationStatus: VerificationStatus.pending,
        isOnline: false,
        licenceNumber: (licenceNumber ?? '').trim(),
        ratingAvg: 5.0,
        completedTrips: 0,
      );
      if ((licenceNumber ?? '').trim().isNotEmpty) {
        final docId = _nextId('doc');
        _documents[docId] = DocumentRecord(
          id: docId,
          ownerId: userId,
          ownerName: profile.fullName,
          docType: DocumentType.licence,
          fileName: 'DL_${licenceNumber!.trim()}.pdf',
          status: DocumentStatus.pending,
          createdAt: DateTime.now(),
        );
      }
      if ((vehicleRegNumber ?? '').trim().isNotEmpty) {
        final vehId = _nextId('veh');
        _vehicles[vehId] = Vehicle(
          id: vehId,
          driverId: userId,
          registrationNumber: vehicleRegNumber!.trim().toUpperCase(),
          vehicleType: vehicleType ?? 'Open Truck',
          capacityTonnes: (capacityTonnes ?? 5.0) > 0 ? (capacityTonnes ?? 5.0) : 5.0,
          verificationStatus: VerificationStatus.pending,
        );
      }
      _pushNotification(
        userId,
        'Verification pending',
        'Upload your licence and truck documents. Admin approval unlocks open loads.',
      );
    }

    _currentUser = profile;
    _recordAudit('REGISTER_${role.name.toUpperCase()}', '${profile.fullName} registered');
    _emitAndPersist();
    return profile;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _emitAndPersist();
  }

  @override
  Future<void> requestAccountDeletion() async {
    _requireActiveUser();
    final uid = _currentUser!.userId;
    final hasActiveTrip = _bookings.values.any((b) {
      if (b.customerId != uid && b.driverId != uid) return false;
      final t = _trips[b.id];
      return t != null && t.status.isActiveTrip;
    });
    if (hasActiveTrip) {
      throw const MarketplaceException(
        'Cannot delete account while an active delivery is in progress.',
      );
    }
    _profiles[uid] = _profiles[uid]!.copyWith(status: AccountStatus.deleted);
    _recordAudit('ACCOUNT_DELETION', 'User $uid requested account deletion');
    _currentUser = null;
    _emitAndPersist();
  }

  @override
  UserProfile? getProfile(String userId) => _profiles[userId];

  @override
  DriverProfile? getDriverProfile(String driverId) => _drivers[driverId];

  @override
  Vehicle? getPrimaryVehicleForDriver(String driverId) {
    for (final v in _vehicles.values) {
      if (v.driverId == driverId) return v;
    }
    return null;
  }

  @override
  List<Vehicle> getVehiclesForDriver(String driverId) =>
      _vehicles.values.where((v) => v.driverId == driverId).toList();

  @override
  List<TransportRequest> getCustomerRequests(String customerId) {
    final user = _currentUser;
    if (user == null) return [];
    if (user.role == UserRole.customer && user.userId != customerId) {
      return [];
    }
    final list = _requests.values
        .where((r) => r.customerId == customerId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  TransportRequest? getRequestAuthorized(String requestId) {
    final user = _currentUser;
    final req = _requests[requestId];
    if (user == null || req == null) return null;
    if (user.role == UserRole.admin) return req;
    if (user.role == UserRole.customer && req.customerId == user.userId) {
      return req;
    }
    // Drivers may only view full private details once booked with them.
    final booking = getBookingForRequest(requestId);
    if (user.role == UserRole.driver && booking?.driverId == user.userId) {
      return req;
    }
    return null;
  }

  @override
  List<PublicLoadSummary> getOpenLoadsForDriver({LoadFilter filter = const LoadFilter()}) {
    final user = _currentUser;
    if (user == null || user.role != UserRole.driver) return [];
    final driver = _drivers[user.userId];
    if (driver == null || !driver.isVerified) return [];

    return _requests.values
        .where((r) => r.status == RequestStatus.open)
        .where((r) {
          if (filter.pickupQuery.isNotEmpty &&
              !r.pickupCity.toLowerCase().contains(filter.pickupQuery.toLowerCase())) {
            return false;
          }
          if (filter.deliveryQuery.isNotEmpty &&
              !r.deliveryCity.toLowerCase().contains(filter.deliveryQuery.toLowerCase())) {
            return false;
          }
          if (filter.vehicleType != null &&
              filter.vehicleType!.isNotEmpty &&
              filter.vehicleType != 'All' &&
              r.goods.vehicleTypeRequired.toLowerCase() !=
                  filter.vehicleType!.toLowerCase()) {
            return false;
          }
          if (filter.minPricePaise != null &&
              r.offeredPricePaise < filter.minPricePaise!) {
            return false;
          }
          if (filter.maxWeightTonnes != null &&
              r.goods.weightInTonnes > filter.maxWeightTonnes!) {
            return false;
          }
          if (filter.pickupDateOnly != null) {
            final d = filter.pickupDateOnly!;
            if (r.pickupAt.year != d.year ||
                r.pickupAt.month != d.month ||
                r.pickupAt.day != d.day) {
              return false;
            }
          }
          return true;
        })
        .map(
          (r) => PublicLoadSummary(
            requestId: r.id,
            pickupCity: r.pickupCity,
            deliveryCity: r.deliveryCity,
            pickupAt: r.pickupAt,
            deliveryDeadline: r.deliveryDeadline,
            offeredPricePaise: r.offeredPricePaise,
            goods: r.goods,
            createdAt: r.createdAt,
          ),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  List<NegotiationThread> getNegotiationsForRequest(String requestId) {
    final user = _currentUser;
    final req = _requests[requestId];
    if (user == null || req == null) return [];
    if (user.role == UserRole.customer && req.customerId != user.userId) {
      return [];
    }
    if (user.role == UserRole.driver) {
      return _negotiations.values
          .where((n) => n.requestId == requestId && n.driverId == user.userId)
          .toList();
    }
    return _negotiations.values
        .where((n) => n.requestId == requestId)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  List<NegotiationThread> getNegotiationsForDriver(String driverId) {
    final user = _currentUser;
    if (user == null) return [];
    if (user.role == UserRole.driver && user.userId != driverId) return [];
    return _negotiations.values
        .where((n) => n.driverId == driverId)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  NegotiationThread? getNegotiation(String negotiationId) {
    final neg = _negotiations[negotiationId];
    final user = _currentUser;
    if (neg == null || user == null) return null;
    if (user.role == UserRole.admin) return neg;
    if (user.role == UserRole.driver && neg.driverId == user.userId) return neg;
    final req = _requests[neg.requestId];
    if (user.role == UserRole.customer && req?.customerId == user.userId) {
      return neg;
    }
    return null;
  }

  @override
  Booking? getBookingForRequest(String requestId) {
    for (final b in _bookings.values) {
      if (b.requestId == requestId) return b;
    }
    return null;
  }

  @override
  Booking? getBookingById(String bookingId) => _bookings[bookingId];

  @override
  List<Booking> getBookingsForCurrentUser() {
    final user = _currentUser;
    if (user == null) return [];
    if (user.role == UserRole.admin) {
      return _bookings.values.toList()
        ..sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
    }
    return _bookings.values
        .where((b) =>
            b.customerId == user.userId || b.driverId == user.userId)
        .toList()
      ..sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
  }

  @override
  Trip? getTripForBooking(String bookingId) => _trips[bookingId];

  @override
  List<ChatMessage> getMessages(String threadKey) =>
      List.unmodifiable(_messages[threadKey] ?? const []);

  @override
  List<AppNotification> getNotificationsForCurrentUser() {
    final user = _currentUser;
    if (user == null) return [];
    return _notifications.where((n) => n.userId == user.userId).toList();
  }

  @override
  int get unreadNotificationCount =>
      getNotificationsForCurrentUser().where((n) => !n.isRead).length;

  @override
  Future<void> markAllNotificationsRead() async {
    final user = _currentUser;
    if (user == null) return;
    for (var i = 0; i < _notifications.length; i++) {
      if (_notifications[i].userId == user.userId && !_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    _emitAndPersist();
  }

  @override
  List<PaymentRecord> getPaymentsForCurrentUser() {
    final user = _currentUser;
    if (user == null) return [];
    if (user.role == UserRole.admin) return _payments.values.toList();
    return _payments.values
        .where((p) => p.customerId == user.userId || p.driverId == user.userId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  PaymentRecord? getPaymentForBooking(String bookingId) {
    for (final p in _payments.values) {
      if (p.bookingId == bookingId) return p;
    }
    return null;
  }

  @override
  ReviewRecord? getReviewForBooking(String bookingId) => _reviews[bookingId];

  @override
  Future<TransportRequest> createTransportRequest(CreateRequestInput input) async {
    _requireRole(UserRole.customer);
    if (input.pickupCity.trim().isEmpty || input.deliveryCity.trim().isEmpty) {
      throw const MarketplaceException('Pickup and delivery cities are required.');
    }
    if (input.pickupAddressPrivate.trim().isEmpty ||
        input.deliveryAddressPrivate.trim().isEmpty) {
      throw const MarketplaceException('Full pickup and delivery addresses are required.');
    }
    if (input.senderPhonePrivate.trim().length < 8 ||
        input.receiverPhonePrivate.trim().length < 8) {
      throw const MarketplaceException('Valid sender and receiver contacts are required.');
    }
    if (input.goods.weightValue <= 0 || input.goods.quantity <= 0) {
      throw const MarketplaceException('Weight and quantity must be positive.');
    }
    if (input.offeredPricePaise <= 0) {
      throw const MarketplaceException('Offered price must be greater than zero.');
    }
    if (input.deliveryDeadline.isBefore(input.pickupAt)) {
      throw const MarketplaceException('Delivery deadline must be after pickup time.');
    }

    final req = TransportRequest(
      id: _nextId('req'),
      customerId: _currentUser!.userId,
      pickupCity: input.pickupCity.trim(),
      deliveryCity: input.deliveryCity.trim(),
      pickupAddressPrivate: input.pickupAddressPrivate.trim(),
      deliveryAddressPrivate: input.deliveryAddressPrivate.trim(),
      senderNamePrivate: input.senderNamePrivate.trim(),
      senderPhonePrivate: input.senderPhonePrivate.trim(),
      receiverNamePrivate: input.receiverNamePrivate.trim(),
      receiverPhonePrivate: input.receiverPhonePrivate.trim(),
      pickupAt: input.pickupAt,
      deliveryDeadline: input.deliveryDeadline,
      offeredPricePaise: input.offeredPricePaise,
      status: RequestStatus.open,
      goods: input.goods,
      createdAt: DateTime.now(),
    );
    _requests[req.id] = req;
    _recordAudit('CREATE_REQUEST', '${req.routeLabel} published');
    _emitAndPersist();
    return req;
  }

  @override
  Future<NegotiationThread> acceptInitialPrice(String requestId) async {
    final driver = _requireVerifiedDriver();
    final req = _requests[requestId];
    if (req == null || req.status != RequestStatus.open) {
      throw const MarketplaceException('This load is no longer open.');
    }
    return submitOfferOrCounter(
      requestId: requestId,
      driverId: driver.userId,
      amountPaise: req.offeredPricePaise,
      note: 'Accepted listed price',
    );
  }

  @override
  Future<NegotiationThread> submitOfferOrCounter({
    required String requestId,
    required String driverId,
    required int amountPaise,
    String note = '',
  }) async {
    _requireActiveUser();
    final role = _currentUser!.role;
    if (role != UserRole.customer && role != UserRole.driver) {
      throw const MarketplaceException('Only customer or driver can negotiate.');
    }
    if (amountPaise <= 0) {
      throw const MarketplaceException('Offer amount must be positive.');
    }

    final req = _requests[requestId];
    if (req == null || req.status != RequestStatus.open) {
      throw const MarketplaceException('This request is no longer open.');
    }

    if (role == UserRole.driver) {
      final d = _requireVerifiedDriver();
      if (d.userId != driverId) {
        throw const MarketplaceException('Cannot submit offer for another driver.');
      }
      final v = getPrimaryVehicleForDriver(driverId);
      if (v == null || !v.isVerified) {
        throw const MarketplaceException('Verified truck is required before bidding.');
      }
    } else if (req.customerId != _currentUser!.userId) {
      throw const MarketplaceException('You can only negotiate on your own requests.');
    }

    NegotiationThread? existing;
    for (final n in _negotiations.values) {
      if (n.requestId == requestId && n.driverId == driverId) {
        existing = n;
        break;
      }
    }

    final now = DateTime.now();
    if (existing == null) {
      if (role != UserRole.driver) {
        throw const MarketplaceException('Driver must send the initial offer.');
      }
      final negId = _nextId('neg');
      final rev = OfferRevision(
        id: _nextId('off'),
        negotiationId: negId,
        requestId: requestId,
        driverId: driverId,
        senderId: _currentUser!.userId,
        senderRole: UserRole.driver,
        amountPaise: amountPaise,
        revision: 1,
        status: NegotiationStatus.pending,
        note: note,
        createdAt: now,
      );
      final thread = NegotiationThread(
        id: negId,
        requestId: requestId,
        driverId: driverId,
        status: NegotiationStatus.pending,
        currentAmountPaise: amountPaise,
        lastActorRole: UserRole.driver,
        revisions: [rev],
        updatedAt: now,
      );
      _negotiations[negId] = thread;
      _pushNotification(
        req.customerId,
        'New driver offer',
        '${_profiles[driverId]?.fullName ?? 'Driver'} offered ${CurrencyFormatter.formatPaise(amountPaise)} for ${req.routeLabel}',
      );
      _emitAndPersist();
      return thread;
    }

    if (existing.status == NegotiationStatus.declined ||
        existing.status == NegotiationStatus.expired ||
        existing.status == NegotiationStatus.closed) {
      throw const MarketplaceException('This negotiation thread is already closed.');
    }

    final updatedRevs = existing.revisions
        .map(
          (r) => (r.status == NegotiationStatus.pending ||
                  r.status == NegotiationStatus.countered)
              ? OfferRevision(
                  id: r.id,
                  negotiationId: r.negotiationId,
                  requestId: r.requestId,
                  driverId: r.driverId,
                  senderId: r.senderId,
                  senderRole: r.senderRole,
                  amountPaise: r.amountPaise,
                  revision: r.revision,
                  status: NegotiationStatus.expired,
                  note: r.note,
                  createdAt: r.createdAt,
                )
              : r,
        )
        .toList();

    final newRev = OfferRevision(
      id: _nextId('off'),
      negotiationId: existing.id,
      requestId: requestId,
      driverId: driverId,
      senderId: _currentUser!.userId,
      senderRole: role,
      amountPaise: amountPaise,
      revision: existing.revisions.length + 1,
      status: NegotiationStatus.countered,
      note: note,
      createdAt: now,
    );
    updatedRevs.add(newRev);

    final updatedThread = NegotiationThread(
      id: existing.id,
      requestId: requestId,
      driverId: driverId,
      status: NegotiationStatus.countered,
      currentAmountPaise: amountPaise,
      lastActorRole: role,
      revisions: updatedRevs,
      updatedAt: now,
    );
    _negotiations[existing.id] = updatedThread;

    final targetUser = role == UserRole.customer ? driverId : req.customerId;
    _pushNotification(
      targetUser,
      'Price updated',
      'New offer of ${CurrencyFormatter.formatPaise(amountPaise)} on ${req.routeLabel}',
    );
    _emitAndPersist();
    return updatedThread;
  }

  @override
  Future<NegotiationThread> acceptLatestOffer(String negotiationId) async {
    _requireActiveUser();
    final role = _currentUser!.role;
    final neg = _negotiations[negotiationId];
    if (neg == null) {
      throw const MarketplaceException('Negotiation not found.');
    }
    final req = _requests[neg.requestId];
    if (req == null || req.status != RequestStatus.open) {
      throw const MarketplaceException('Request is no longer open.');
    }
    if (role == UserRole.driver && neg.driverId != _currentUser!.userId) {
      throw const MarketplaceException('Unauthorized driver.');
    }
    if (role == UserRole.customer && req.customerId != _currentUser!.userId) {
      throw const MarketplaceException('Unauthorized customer.');
    }
    if (!neg.canAcceptBy(role)) {
      throw const MarketplaceException(
        'Cannot accept stale or self-sent offer. Wait for the other party.',
      );
    }

    final now = DateTime.now();
    final revs = neg.revisions
        .map(
          (r) => r.revision == neg.revisions.length
              ? OfferRevision(
                  id: r.id,
                  negotiationId: r.negotiationId,
                  requestId: r.requestId,
                  driverId: r.driverId,
                  senderId: r.senderId,
                  senderRole: r.senderRole,
                  amountPaise: r.amountPaise,
                  revision: r.revision,
                  status: NegotiationStatus.accepted,
                  note: r.note,
                  createdAt: r.createdAt,
                )
              : r,
        )
        .toList();

    final updated = NegotiationThread(
      id: neg.id,
      requestId: neg.requestId,
      driverId: neg.driverId,
      status: NegotiationStatus.accepted,
      currentAmountPaise: neg.currentAmountPaise,
      lastActorRole: role,
      revisions: revs,
      updatedAt: now,
    );
    _negotiations[neg.id] = updated;

    final otherId = role == UserRole.customer ? neg.driverId : req.customerId;
    _pushNotification(
      otherId,
      'Offer accepted',
      'Agreed amount ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)} on ${req.routeLabel}',
    );
    _emitAndPersist();
    return updated;
  }

  @override
  Future<NegotiationThread> declineNegotiation(String negotiationId) async {
    _requireActiveUser();
    final role = _currentUser!.role;
    final neg = _negotiations[negotiationId];
    if (neg == null) {
      throw const MarketplaceException('Negotiation not found.');
    }
    final req = _requests[neg.requestId];
    if (req == null) {
      throw const MarketplaceException('Request not found.');
    }
    if (role == UserRole.driver && neg.driverId != _currentUser!.userId) {
      throw const MarketplaceException('Unauthorized driver.');
    }
    if (role == UserRole.customer && req.customerId != _currentUser!.userId) {
      throw const MarketplaceException('Unauthorized customer.');
    }
    if (neg.status == NegotiationStatus.closed ||
        neg.status == NegotiationStatus.declined) {
      return neg;
    }

    final updated = NegotiationThread(
      id: neg.id,
      requestId: neg.requestId,
      driverId: neg.driverId,
      status: NegotiationStatus.declined,
      currentAmountPaise: neg.currentAmountPaise,
      lastActorRole: role,
      revisions: neg.revisions,
      updatedAt: DateTime.now(),
    );
    _negotiations[neg.id] = updated;
    _emitAndPersist();
    return updated;
  }

  @override
  Future<Booking> confirmDriverBooking({
    required String requestId,
    required String negotiationId,
    required String idempotencyKey,
  }) async {
    _requireRole(UserRole.customer);

    // Idempotent repeated tap guard
    final existingByKey = _idempotencyToBookingId[idempotencyKey];
    if (existingByKey != null && _bookings[existingByKey] != null) {
      return _bookings[existingByKey]!;
    }

    final req = _requests[requestId];
    if (req == null || req.customerId != _currentUser!.userId) {
      throw const MarketplaceException('Request not found or unauthorized.');
    }

    // Unique booking per request guard
    final alreadyBooked = getBookingForRequest(requestId);
    if (alreadyBooked != null) {
      throw const MarketplaceException('A driver is already confirmed for this request.');
    }
    if (req.status != RequestStatus.open) {
      throw const MarketplaceException('Request is no longer open for booking.');
    }

    final neg = _negotiations[negotiationId];
    if (neg == null ||
        neg.requestId != requestId ||
        neg.status == NegotiationStatus.declined ||
        neg.status == NegotiationStatus.closed ||
        neg.status == NegotiationStatus.expired) {
      throw const MarketplaceException('Selected offer is no longer active.');
    }

    final driver = _drivers[neg.driverId];
    if (driver == null || !driver.isVerified) {
      throw const MarketplaceException('Selected driver is not verified.');
    }
    final vehicle = getPrimaryVehicleForDriver(neg.driverId);
    if (vehicle == null || !vehicle.isVerified) {
      throw const MarketplaceException('Driver vehicle is not verified.');
    }

    final now = DateTime.now();
    final bookingId = _nextId('book');
    final booking = Booking(
      id: bookingId,
      requestId: requestId,
      negotiationId: negotiationId,
      customerId: req.customerId,
      driverId: neg.driverId,
      vehicleId: vehicle.id,
      agreedAmountPaise: neg.currentAmountPaise,
      confirmedAt: now,
      idempotencyKey: idempotencyKey,
    );
    _bookings[bookingId] = booking;
    _idempotencyToBookingId[idempotencyKey] = bookingId;

    _trips[bookingId] = Trip(
      id: _nextId('trip'),
      bookingId: bookingId,
      status: RequestStatus.booked,
      updatedAt: now,
    );

    _requests[requestId] = req.copyWith(status: RequestStatus.booked);

    // Close all competing negotiations & mark chosen accepted
    for (final entry in _negotiations.entries.toList()) {
      if (entry.value.requestId != requestId) continue;
      final isWinner = entry.key == negotiationId;
      _negotiations[entry.key] = NegotiationThread(
        id: entry.value.id,
        requestId: entry.value.requestId,
        driverId: entry.value.driverId,
        status: isWinner ? NegotiationStatus.accepted : NegotiationStatus.closed,
        currentAmountPaise: entry.value.currentAmountPaise,
        lastActorRole: entry.value.lastActorRole,
        revisions: entry.value.revisions,
        updatedAt: now,
      );
      if (!isWinner) {
        _pushNotification(
          entry.value.driverId,
          'Load booked with another driver',
          '${req.routeLabel} has been confirmed with another driver.',
        );
      }
    }

    _pushNotification(
      neg.driverId,
      'Booking confirmed!',
      'Customer confirmed ${req.routeLabel} at ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)}.',
    );
    _pushNotification(
      req.customerId,
      'Driver confirmed',
      '${_profiles[neg.driverId]?.fullName ?? 'Driver'} booked for ${req.routeLabel}.',
    );
    _recordAudit(
      'CONFIRM_BOOKING',
      'Booking $bookingId confirmed for ${req.routeLabel} at ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)}',
    );
    _emitAndPersist();
    return booking;
  }

  @override
  Future<void> cancelBookingOrRequest({
    required String requestId,
    required String reason,
  }) async {
    _requireActiveUser();
    final req = _requests[requestId];
    if (req == null) {
      throw const MarketplaceException('Request not found.');
    }
    final user = _currentUser!;
    if (user.role == UserRole.customer && req.customerId != user.userId) {
      throw const MarketplaceException('Only the owner can cancel this request.');
    }

    final booking = getBookingForRequest(requestId);
    if (req.status == RequestStatus.pickedUp ||
        req.status == RequestStatus.inTransit ||
        req.status == RequestStatus.delivered ||
        req.status == RequestStatus.completed) {
      throw const MarketplaceException(
        'Cannot cancel after goods pickup. Please raise a support issue.',
      );
    }

    final now = DateTime.now();
    _requests[requestId] = req.copyWith(status: RequestStatus.cancelled);

    if (booking != null) {
      final trip = _trips[booking.id];
      if (trip != null) {
        // Stop GPS tracking on cancellation
        _trips[booking.id] = trip.copyWith(
          status: RequestStatus.cancelled,
          cancelledAt: now,
          cancellationReason: reason,
          gpsSharingEnabled: false,
          updatedAt: now,
        );
      }
      _pushNotification(
        booking.driverId,
        'Booking cancelled',
        '${req.routeLabel} was cancelled: $reason',
      );
    }

    for (final entry in _negotiations.entries.toList()) {
      if (entry.value.requestId == requestId) {
        _negotiations[entry.key] = NegotiationThread(
          id: entry.value.id,
          requestId: entry.value.requestId,
          driverId: entry.value.driverId,
          status: NegotiationStatus.closed,
          currentAmountPaise: entry.value.currentAmountPaise,
          lastActorRole: entry.value.lastActorRole,
          revisions: entry.value.revisions,
          updatedAt: now,
        );
      }
    }

    _recordAudit('CANCEL_REQUEST', 'Request $requestId cancelled: $reason');
    _emitAndPersist();
  }

  @override
  Future<Trip> advanceTripStatus({
    required String tripId,
    required RequestStatus nextStatus,
    String? notes,
    String? proofPhotoLabel,
    bool proofOtpVerified = false,
  }) async {
    _requireActiveUser();
    Trip? target;
    Booking? booking;
    for (final entry in _trips.entries) {
      if (entry.value.id == tripId) {
        target = entry.value;
        booking = _bookings[entry.key];
        break;
      }
    }
    if (target == null || booking == null) {
      throw const MarketplaceException('Trip not found.');
    }

    if (_currentUser!.role == UserRole.driver &&
        booking.driverId != _currentUser!.userId) {
      throw const MarketplaceException('Only assigned driver can update this trip.');
    }
    if (_currentUser!.role == UserRole.customer) {
      throw const MarketplaceException('Customer cannot advance trip delivery status.');
    }

    const allowed = {
      RequestStatus.booked: RequestStatus.driverArriving,
      RequestStatus.driverArriving: RequestStatus.pickedUp,
      RequestStatus.pickedUp: RequestStatus.inTransit,
      RequestStatus.inTransit: RequestStatus.delivered,
      RequestStatus.delivered: RequestStatus.completed,
    };

    if (allowed[target.status] != nextStatus) {
      throw MarketplaceException(
        'Invalid transition from ${target.status.code} to ${nextStatus.code}.',
      );
    }

    if (nextStatus == RequestStatus.delivered &&
        (proofPhotoLabel == null || proofPhotoLabel.isEmpty) &&
        !proofOtpVerified) {
      throw const MarketplaceException(
        'Delivery proof (photo or OTP) is required to mark Delivered.',
      );
    }

    final now = DateTime.now();
    // Stop background tracking once delivered/completed
    final keepGps = nextStatus.allowsGpsTracking ? target.gpsSharingEnabled : false;
    final updated = target.copyWith(
      status: nextStatus,
      updatedAt: now,
      driverArrivingAt:
          nextStatus == RequestStatus.driverArriving ? now : target.driverArrivingAt,
      pickedUpAt: nextStatus == RequestStatus.pickedUp ? now : target.pickedUpAt,
      inTransitAt: nextStatus == RequestStatus.inTransit ? now : target.inTransitAt,
      deliveredAt: nextStatus == RequestStatus.delivered ? now : target.deliveredAt,
      completedAt: nextStatus == RequestStatus.completed ? now : target.completedAt,
      proofPhotoLabel: proofPhotoLabel ?? target.proofPhotoLabel,
      proofOtpVerified: proofOtpVerified || target.proofOtpVerified,
      proofNotes: notes ?? target.proofNotes,
      gpsSharingEnabled: keepGps,
    );

    _trips[booking.id] = updated;
    _requests[booking.requestId] =
        _requests[booking.requestId]!.copyWith(status: nextStatus);

    if (nextStatus == RequestStatus.completed) {
      final d = _drivers[booking.driverId];
      if (d != null) {
        _drivers[booking.driverId] =
            d.copyWith(completedTrips: d.completedTrips + 1);
      }
    }

    final req = _requests[booking.requestId]!;
    _pushNotification(
      booking.customerId,
      'Trip update: ${nextStatus.code.replaceAll('_', ' ')}',
      'Your shipment ${req.routeLabel} is now ${nextStatus.code.replaceAll('_', ' ').toLowerCase()}.',
    );
    _recordAudit(
      'TRIP_${nextStatus.code}',
      'Trip ${updated.id} moved to ${nextStatus.code}',
    );
    _emitAndPersist();
    return updated;
  }

  @override
  Future<void> setTripGpsSharing({
    required String tripId,
    required bool enabled,
  }) async {
    _requireRole(UserRole.driver);
    for (final entry in _trips.entries) {
      if (entry.value.id == tripId) {
        final booking = _bookings[entry.key]!;
        if (booking.driverId != _currentUser!.userId) {
          throw const MarketplaceException('Unauthorized trip GPS toggle.');
        }
        if (enabled && !entry.value.status.allowsGpsTracking) {
          throw const MarketplaceException(
            'GPS sharing is only permitted during active trips.',
          );
        }
        _trips[entry.key] = entry.value.copyWith(gpsSharingEnabled: enabled);
        _emitAndPersist();
        return;
      }
    }
  }

  @override
  Future<void> recordTrackingPing({
    required String tripId,
    required double lat,
    required double lng,
    String? label,
  }) async {
    _requireRole(UserRole.driver);
    for (final entry in _trips.entries) {
      if (entry.value.id == tripId) {
        final booking = _bookings[entry.key]!;
        if (booking.driverId != _currentUser!.userId) {
          throw const MarketplaceException('Unauthorized GPS ping.');
        }
        if (!entry.value.status.allowsGpsTracking) {
          throw const MarketplaceException(
            'Tracking is stopped outside active trips.',
          );
        }
        final pts = [
          ...entry.value.trackingPoints,
          TrackingPoint(
            lat: lat,
            lng: lng,
            recordedAt: DateTime.now(),
            label: label,
          ),
        ];
        _trips[entry.key] = entry.value.copyWith(
          gpsSharingEnabled: true,
          trackingPoints: pts,
        );
        _emitAndPersist();
        return;
      }
    }
  }

  @override
  Future<void> toggleDriverOnline(bool isOnline) async {
    _requireRole(UserRole.driver);
    final d = _drivers[_currentUser!.userId];
    if (d == null) return;
    _drivers[d.userId] = d.copyWith(isOnline: isOnline);
    _emitAndPersist();
  }

  @override
  Future<void> submitDriverVerificationDocs({
    required String licenceNumber,
    required String registrationNumber,
    required String vehicleType,
    required double capacityTonnes,
    required String rcDocName,
    required String insuranceDocName,
    required String permitDocName,
  }) async {
    _requireRole(UserRole.driver);
    final uid = _currentUser!.userId;
    final profile = _profiles[uid]!;

    final existingDriver = _drivers[uid]!;
    _drivers[uid] = existingDriver.copyWith(
      licenceNumber: licenceNumber.trim(),
      verificationStatus: VerificationStatus.pending,
    );

    final existingVehicle = getPrimaryVehicleForDriver(uid);
    final vehId = existingVehicle?.id ?? _nextId('veh');
    _vehicles[vehId] = Vehicle(
      id: vehId,
      driverId: uid,
      registrationNumber: registrationNumber.trim().toUpperCase(),
      vehicleType: vehicleType,
      capacityTonnes: capacityTonnes,
      verificationStatus: VerificationStatus.pending,
      rcDocName: rcDocName,
      insuranceDocName: insuranceDocName,
      permitDocName: permitDocName,
    );

    void addDoc(DocumentType type, String name) {
      final docId = _nextId('doc');
      _documents[docId] = DocumentRecord(
        id: docId,
        ownerId: uid,
        ownerName: profile.fullName,
        docType: type,
        fileName: name,
        status: DocumentStatus.pending,
        createdAt: DateTime.now(),
      );
    }

    addDoc(DocumentType.licence, 'DL_${licenceNumber.trim()}.pdf');
    addDoc(DocumentType.rc, rcDocName);
    addDoc(DocumentType.insurance, insuranceDocName);
    addDoc(DocumentType.permit, permitDocName);

    _recordAudit('DRIVER_SUBMIT_DOCS', '${profile.fullName} submitted verification documents');
    _emitAndPersist();
  }

  @override
  Future<PaymentRecord> payForBooking({
    required String bookingId,
    required String transactionReference,
  }) async {
    _requireRole(UserRole.customer);
    final booking = _bookings[bookingId];
    if (booking == null || booking.customerId != _currentUser!.userId) {
      throw const MarketplaceException('Booking not found.');
    }
    final existing = getPaymentForBooking(bookingId);
    if (existing != null && existing.status == PaymentStatus.paid) {
      return existing;
    }

    final duplicateRef = _payments.values.any(
      (p) => p.transactionReference == transactionReference,
    );
    if (duplicateRef) {
      throw const MarketplaceException('Duplicate payment transaction reference.');
    }

    final fee = CurrencyFormatter.calculatePlatformFeePaise(
      booking.agreedAmountPaise,
      rateBps: AppConfig.defaultCommissionBps,
    );
    final netDriver = CurrencyFormatter.calculateDriverNetPaise(
      booking.agreedAmountPaise,
      rateBps: AppConfig.defaultCommissionBps,
    );

    final now = DateTime.now();
    final payId = _nextId('pay');
    final record = PaymentRecord(
      id: payId,
      bookingId: bookingId,
      customerId: booking.customerId,
      driverId: booking.driverId,
      agreedFarePaise: booking.agreedAmountPaise,
      paidAmountPaise: booking.agreedAmountPaise,
      refundAmountPaise: 0,
      status: PaymentStatus.paid,
      transactionReference: transactionReference,
      platformFeePaise: fee,
      driverPayoutPaise: netDriver,
      invoiceNumber: 'INV-2026-${_idCounter + 1}',
      lrNumber: 'LR-GJ-${_idCounter + 501}',
      createdAt: now,
      paidAt: now,
    );
    _payments[payId] = record;

    _pushNotification(
      booking.driverId,
      'Payment received',
      'Customer paid ${CurrencyFormatter.formatPaise(booking.agreedAmountPaise)}. Your net payout: ${CurrencyFormatter.formatPaise(netDriver)}.',
    );
    _recordAudit('PAYMENT_PAID', 'Payment $transactionReference for booking $bookingId');
    _emitAndPersist();
    return record;
  }

  @override
  Future<ReviewRecord> submitReview({
    required String bookingId,
    required int rating,
    required String comment,
  }) async {
    _requireRole(UserRole.customer);
    final booking = _bookings[bookingId];
    if (booking == null || booking.customerId != _currentUser!.userId) {
      throw const MarketplaceException('Booking not found.');
    }
    if (rating < 1 || rating > 5) {
      throw const MarketplaceException('Rating must be between 1 and 5.');
    }
    final review = ReviewRecord(
      id: _nextId('rev'),
      bookingId: bookingId,
      authorId: _currentUser!.userId,
      targetUserId: booking.driverId,
      rating: rating,
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    _reviews[bookingId] = review;
    _emitAndPersist();
    return review;
  }

  @override
  Future<ChatMessage> sendChatMessage({
    required String threadKey,
    required String body,
  }) async {
    _requireActiveUser();
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      throw const MarketplaceException('Message cannot be empty.');
    }
    final msg = ChatMessage(
      id: _nextId('msg'),
      threadKey: threadKey,
      senderId: _currentUser!.userId,
      senderName: _currentUser!.fullName,
      senderRole: _currentUser!.role,
      body: trimmed,
      createdAt: DateTime.now(),
    );
    _messages.putIfAbsent(threadKey, () => []).add(msg);
    _emitAndPersist();
    return msg;
  }

  @override
  Future<ComplaintRecord> fileComplaint({
    String? bookingId,
    required String category,
    required String description,
  }) async {
    _requireActiveUser();
    if (description.trim().isEmpty) {
      throw const MarketplaceException('Please describe your issue.');
    }
    final c = ComplaintRecord(
      id: _nextId('cmp'),
      reporterId: _currentUser!.userId,
      reporterName: _currentUser!.fullName,
      bookingId: bookingId,
      category: category,
      description: description.trim(),
      status: ComplaintStatus.open,
      createdAt: DateTime.now(),
    );
    _complaints[c.id] = c;
    _recordAudit('FILE_COMPLAINT', 'Complaint ${c.id} opened by ${_currentUser!.fullName}');
    _emitAndPersist();
    return c;
  }

  // Admin queries & actions
  @override
  List<UserProfile> getAllUsersForAdmin() {
    _requireRole(UserRole.admin);
    return _profiles.values.toList();
  }

  @override
  List<DriverProfile> getAllDriversForAdmin() {
    _requireRole(UserRole.admin);
    return _drivers.values.toList();
  }

  @override
  List<DocumentRecord> getVerificationQueueForAdmin() {
    _requireRole(UserRole.admin);
    return _documents.values.toList()
      ..sort((a, b) => a.status == DocumentStatus.pending ? -1 : 1);
  }

  @override
  List<TransportRequest> getAllRequestsForAdmin() {
    _requireRole(UserRole.admin);
    return _requests.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  List<Booking> getAllBookingsForAdmin() {
    _requireRole(UserRole.admin);
    return _bookings.values.toList()
      ..sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
  }

  @override
  List<PaymentRecord> getAllPaymentsForAdmin() {
    _requireRole(UserRole.admin);
    return _payments.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  List<ComplaintRecord> getComplaintsForAdmin() {
    _requireRole(UserRole.admin);
    return _complaints.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  List<AuditLogEntry> getAuditLogsForAdmin() {
    _requireRole(UserRole.admin);
    return List.unmodifiable(_auditLogs);
  }

  @override
  Future<void> adminReviewDriverVerification({
    required String driverId,
    required bool approve,
    String? reason,
  }) async {
    _requireRole(UserRole.admin);
    final driver = _drivers[driverId];
    if (driver == null) throw const MarketplaceException('Driver not found.');

    _drivers[driverId] = driver.copyWith(
      verificationStatus:
          approve ? VerificationStatus.verified : VerificationStatus.rejected,
      rejectionReason: approve ? null : (reason ?? 'Incomplete documents'),
    );

    for (final entry in _vehicles.entries.toList()) {
      if (entry.value.driverId == driverId) {
        _vehicles[entry.key] = entry.value.copyWith(
          verificationStatus:
              approve ? VerificationStatus.verified : VerificationStatus.rejected,
        );
      }
    }

    for (final entry in _documents.entries.toList()) {
      if (entry.value.ownerId == driverId) {
        _documents[entry.key] = entry.value.copyWith(
          status: approve ? DocumentStatus.approved : DocumentStatus.rejected,
          rejectionReason: approve ? null : reason,
        );
      }
    }

    _pushNotification(
      driverId,
      approve ? 'Verification approved' : 'Verification rejected',
      approve
          ? 'You can now browse open loads and submit offers.'
          : 'Please review your documents: ${reason ?? 'Verification rejected'}',
    );
    _recordAudit(
      approve ? 'APPROVE_DRIVER' : 'REJECT_DRIVER',
      'Driver $driverId ${approve ? 'approved' : 'rejected'}',
    );
    _emitAndPersist();
  }

  @override
  Future<void> adminReviewDocument({
    required String documentId,
    required bool approve,
    String? reason,
  }) async {
    _requireRole(UserRole.admin);
    final doc = _documents[documentId];
    if (doc == null) throw const MarketplaceException('Document not found.');
    _documents[documentId] = doc.copyWith(
      status: approve ? DocumentStatus.approved : DocumentStatus.rejected,
      rejectionReason: approve ? null : reason,
    );
    _recordAudit('REVIEW_DOCUMENT', 'Document $documentId ${approve ? 'approved' : 'rejected'}');
    _emitAndPersist();
  }

  @override
  Future<void> adminSetUserSuspension({
    required String userId,
    required bool suspend,
    required String reason,
  }) async {
    _requireRole(UserRole.admin);
    if (suspend && reason.trim().isEmpty) {
      throw const MarketplaceException('Suspension reason is required.');
    }
    final user = _profiles[userId];
    if (user == null) throw const MarketplaceException('User not found.');
    if (user.role == UserRole.admin) {
      throw const MarketplaceException('Cannot suspend admin account.');
    }

    _profiles[userId] = user.copyWith(
      status: suspend ? AccountStatus.suspended : AccountStatus.active,
      suspensionReason: suspend ? reason.trim() : null,
    );
    _recordAudit(
      suspend ? 'SUSPEND_USER' : 'REACTIVATE_USER',
      'User $userId (${user.fullName}): $reason',
    );
    _emitAndPersist();
  }

  @override
  Future<void> adminResolveComplaint({
    required String complaintId,
    required ComplaintStatus status,
    required String resolutionNotes,
  }) async {
    _requireRole(UserRole.admin);
    final c = _complaints[complaintId];
    if (c == null) throw const MarketplaceException('Complaint not found.');
    _complaints[complaintId] = c.copyWith(
      status: status,
      resolutionNotes: resolutionNotes.trim(),
    );
    _recordAudit('RESOLVE_COMPLAINT', 'Complaint $complaintId -> ${status.name}');
    _emitAndPersist();
  }

  void _seed() {
    final now = DateTime.now();

    _profiles['cust-1'] = const UserProfile(
      userId: 'cust-1',
      role: UserRole.customer,
      status: AccountStatus.active,
      fullName: 'Chirag Patel',
      phone: '+91 98250 11223',
      city: 'Rajkot',
      preferredLanguage: 'en',
    );

    _profiles['drv-1'] = const UserProfile(
      userId: 'drv-1',
      role: UserRole.driver,
      status: AccountStatus.active,
      fullName: 'Ramesh Jadeja',
      phone: '+91 98791 44556',
      city: 'Rajkot',
      preferredLanguage: 'en',
    );
    _drivers['drv-1'] = const DriverProfile(
      userId: 'drv-1',
      verificationStatus: VerificationStatus.verified,
      isOnline: true,
      licenceNumber: 'GJ03-2019004512',
      ratingAvg: 4.8,
      completedTrips: 42,
    );
    _vehicles['veh-1'] = const Vehicle(
      id: 'veh-1',
      driverId: 'drv-1',
      registrationNumber: 'GJ-03-BT-4521',
      vehicleType: 'Open Truck',
      capacityTonnes: 8.0,
      verificationStatus: VerificationStatus.verified,
      rcDocName: 'RC_GJ03BT4521.pdf',
      insuranceDocName: 'INS_2026_4521.pdf',
      permitDocName: 'PERMIT_GJ_4521.pdf',
    );

    _profiles['drv-2'] = const UserProfile(
      userId: 'drv-2',
      role: UserRole.driver,
      status: AccountStatus.active,
      fullName: 'Mahesh Gohil',
      phone: '+91 99241 77889',
      city: 'Morbi',
      preferredLanguage: 'gu',
    );
    _drivers['drv-2'] = const DriverProfile(
      userId: 'drv-2',
      verificationStatus: VerificationStatus.verified,
      isOnline: true,
      licenceNumber: 'GJ36-2018007891',
      ratingAvg: 4.9,
      completedTrips: 67,
    );
    _vehicles['veh-2'] = const Vehicle(
      id: 'veh-2',
      driverId: 'drv-2',
      registrationNumber: 'GJ-36-T-8801',
      vehicleType: 'Container 14ft',
      capacityTonnes: 7.0,
      verificationStatus: VerificationStatus.verified,
      rcDocName: 'RC_GJ36T8801.pdf',
      insuranceDocName: 'INS_2026_8801.pdf',
      permitDocName: 'PERMIT_NAT_8801.pdf',
    );

    _profiles['drv-3'] = const UserProfile(
      userId: 'drv-3',
      role: UserRole.driver,
      status: AccountStatus.active,
      fullName: 'Kiran Parmar',
      phone: '+91 97123 33445',
      city: 'Bhavnagar',
      preferredLanguage: 'hi',
    );
    _drivers['drv-3'] = const DriverProfile(
      userId: 'drv-3',
      verificationStatus: VerificationStatus.pending,
      isOnline: false,
      licenceNumber: 'GJ04-2021003344',
      ratingAvg: 5.0,
      completedTrips: 0,
    );
    _vehicles['veh-3'] = const Vehicle(
      id: 'veh-3',
      driverId: 'drv-3',
      registrationNumber: 'GJ-04-W-2190',
      vehicleType: 'Mini Truck (Eicher)',
      capacityTonnes: 4.5,
      verificationStatus: VerificationStatus.pending,
      rcDocName: 'RC_GJ04W2190.pdf',
      insuranceDocName: 'INS_GJ04W2190.pdf',
      permitDocName: 'PERMIT_GJ04W2190.pdf',
    );

    _profiles['adm-1'] = const UserProfile(
      userId: 'adm-1',
      role: UserRole.admin,
      status: AccountStatus.active,
      fullName: 'Platform Admin',
      phone: '+91 90000 00001',
      city: 'Ahmedabad',
      preferredLanguage: 'en',
    );

    // Seed Request 1: Rajkot -> Ahmedabad | 5 tonnes | ₹8,000 (Spec Page 4 & 5)
    _requests['req-1'] = TransportRequest(
      id: 'req-1',
      customerId: 'cust-1',
      pickupCity: 'Rajkot',
      deliveryCity: 'Ahmedabad',
      pickupAddressPrivate: 'Plot 14, Shapar Veraval GIDC, Rajkot 360024',
      deliveryAddressPrivate: 'Narol Industrial Estate Gate 3, Ahmedabad 382405',
      senderNamePrivate: 'Chirag Patel',
      senderPhonePrivate: '+91 98250 11223',
      receiverNamePrivate: 'Hitesh Shah',
      receiverPhonePrivate: '+91 98240 55667',
      pickupAt: now.add(const Duration(hours: 18)),
      deliveryDeadline: now.add(const Duration(days: 2)),
      offeredPricePaise: 800000, // ₹8,000
      status: RequestStatus.open,
      goods: const GoodsDetails(
        goodsType: 'Ceramic Tiles',
        description: '120 boxes of floor tiles on wooden pallets',
        weightValue: 5,
        weightUnit: 'tonnes',
        quantity: 120,
        dimensionsText: '4 x 4 x 5 ft pallets',
        vehicleTypeRequired: 'Open Truck',
        loadingUnloadingNeeded: true,
        handlingInstructions: 'Keep dry, use tarpaulin cover',
        photoLabels: ['pallets_front.jpg', 'warehouse_stack.jpg'],
      ),
      createdAt: now.subtract(const Duration(hours: 3)),
    );

    // Seed Negotiations on req-1 (Driver A accepts ₹8,000; Driver B offers ₹9,000)
    _negotiations['neg-1'] = NegotiationThread(
      id: 'neg-1',
      requestId: 'req-1',
      driverId: 'drv-1',
      status: NegotiationStatus.pending,
      currentAmountPaise: 800000,
      lastActorRole: UserRole.driver,
      updatedAt: now.subtract(const Duration(minutes: 45)),
      revisions: [
        OfferRevision(
          id: 'off-1',
          negotiationId: 'neg-1',
          requestId: 'req-1',
          driverId: 'drv-1',
          senderId: 'drv-1',
          senderRole: UserRole.driver,
          amountPaise: 800000,
          revision: 1,
          status: NegotiationStatus.pending,
          note: 'Accepted ₹8,000. Ready at Shapar GIDC.',
          createdAt: now.subtract(const Duration(minutes: 45)),
        ),
      ],
    );

    _negotiations['neg-2'] = NegotiationThread(
      id: 'neg-2',
      requestId: 'req-1',
      driverId: 'drv-2',
      status: NegotiationStatus.countered,
      currentAmountPaise: 900000,
      lastActorRole: UserRole.driver,
      updatedAt: now.subtract(const Duration(minutes: 25)),
      revisions: [
        OfferRevision(
          id: 'off-2',
          negotiationId: 'neg-2',
          requestId: 'req-1',
          driverId: 'drv-2',
          senderId: 'drv-2',
          senderRole: UserRole.driver,
          amountPaise: 900000,
          revision: 1,
          status: NegotiationStatus.countered,
          note: 'Closed container protection included.',
          createdAt: now.subtract(const Duration(minutes: 25)),
        ),
      ],
    );

    // Seed Request 2: Active delivery Rajkot -> Surat • In transit (Spec Page 3)
    _requests['req-2'] = TransportRequest(
      id: 'req-2',
      customerId: 'cust-1',
      pickupCity: 'Rajkot',
      deliveryCity: 'Surat',
      pickupAddressPrivate: 'Metoda GIDC Phase 2, Rajkot 360021',
      deliveryAddressPrivate: 'Sachin GIDC Road 4, Surat 394230',
      senderNamePrivate: 'Chirag Patel',
      senderPhonePrivate: '+91 98250 11223',
      receiverNamePrivate: 'Nilesh Desai',
      receiverPhonePrivate: '+91 98254 99887',
      pickupAt: now.subtract(const Duration(hours: 6)),
      deliveryDeadline: now.add(const Duration(hours: 10)),
      offeredPricePaise: 1150000, // ₹11,500
      status: RequestStatus.inTransit,
      goods: const GoodsDetails(
        goodsType: 'Auto Parts',
        description: '48 sealed cartons of precision brass fittings',
        weightValue: 3.5,
        weightUnit: 'tonnes',
        quantity: 48,
        dimensionsText: '60 x 40 x 40 cm each',
        vehicleTypeRequired: 'Container 14ft',
        loadingUnloadingNeeded: false,
        handlingInstructions: 'Fragile cartons — do not stack above 3 layers',
        photoLabels: ['cartons_loaded.jpg'],
      ),
      createdAt: now.subtract(const Duration(days: 1)),
    );
    _negotiations['neg-3'] = NegotiationThread(
      id: 'neg-3',
      requestId: 'req-2',
      driverId: 'drv-2',
      status: NegotiationStatus.accepted,
      currentAmountPaise: 1150000,
      lastActorRole: UserRole.customer,
      updatedAt: now.subtract(const Duration(hours: 14)),
      revisions: [
        OfferRevision(
          id: 'off-3',
          negotiationId: 'neg-3',
          requestId: 'req-2',
          driverId: 'drv-2',
          senderId: 'drv-2',
          senderRole: UserRole.driver,
          amountPaise: 1150000,
          revision: 1,
          status: NegotiationStatus.accepted,
          note: 'Accepted ₹11,500',
          createdAt: now.subtract(const Duration(hours: 14)),
        ),
      ],
    );
    _bookings['book-1'] = Booking(
      id: 'book-1',
      requestId: 'req-2',
      negotiationId: 'neg-3',
      customerId: 'cust-1',
      driverId: 'drv-2',
      vehicleId: 'veh-2',
      agreedAmountPaise: 1150000,
      confirmedAt: now.subtract(const Duration(hours: 12)),
      idempotencyKey: 'seed-book-1',
    );
    _trips['book-1'] = Trip(
      id: 'trip-1',
      bookingId: 'book-1',
      status: RequestStatus.inTransit,
      updatedAt: now.subtract(const Duration(minutes: 20)),
      driverArrivingAt: now.subtract(const Duration(hours: 7)),
      pickedUpAt: now.subtract(const Duration(hours: 5)),
      inTransitAt: now.subtract(const Duration(hours: 4)),
      gpsSharingEnabled: true,
      trackingPoints: [
        TrackingPoint(
          lat: 22.3039,
          lng: 70.8022,
          recordedAt: now.subtract(const Duration(hours: 5)),
          label: 'Rajkot Pickup',
        ),
        TrackingPoint(
          lat: 22.3072,
          lng: 73.1812,
          recordedAt: now.subtract(const Duration(minutes: 20)),
          label: 'Near Vadodara Bypass',
        ),
      ],
    );

    // Seed Request 3: Open load Morbi -> Vadodara
    _requests['req-3'] = TransportRequest(
      id: 'req-3',
      customerId: 'cust-1',
      pickupCity: 'Morbi',
      deliveryCity: 'Vadodara',
      pickupAddressPrivate: '8A National Highway Ceramic Zone, Morbi',
      deliveryAddressPrivate: 'Makarpura GIDC Plot 88, Vadodara',
      senderNamePrivate: 'Chirag Patel',
      senderPhonePrivate: '+91 98250 11223',
      receiverNamePrivate: 'Amit Trivedi',
      receiverPhonePrivate: '+91 98980 22334',
      pickupAt: now.add(const Duration(days: 1, hours: 6)),
      deliveryDeadline: now.add(const Duration(days: 3)),
      offeredPricePaise: 1000000, // ₹10,000
      status: RequestStatus.open,
      goods: const GoodsDetails(
        goodsType: 'Sanitaryware',
        description: '90 crates packed in corrugated boxes',
        weightValue: 6,
        weightUnit: 'tonnes',
        quantity: 90,
        dimensionsText: 'Standard crates',
        vehicleTypeRequired: 'Open Truck',
        loadingUnloadingNeeded: true,
        handlingInstructions: 'Strap crates securely',
        photoLabels: ['crates.jpg'],
      ),
      createdAt: now.subtract(const Duration(hours: 6)),
    );

    // Seed Request 4: Completed trip + paid payment (₹10,000 -> ₹500 fee, ₹9,500 driver)
    _requests['req-4'] = TransportRequest(
      id: 'req-4',
      customerId: 'cust-1',
      pickupCity: 'Ahmedabad',
      deliveryCity: 'Jamnagar',
      pickupAddressPrivate: 'Bavla Logistics Park, Ahmedabad',
      deliveryAddressPrivate: 'Dared GIDC Phase 3, Jamnagar',
      senderNamePrivate: 'Chirag Patel',
      senderPhonePrivate: '+91 98250 11223',
      receiverNamePrivate: 'Kishore Mehta',
      receiverPhonePrivate: '+91 98251 66778',
      pickupAt: now.subtract(const Duration(days: 5)),
      deliveryDeadline: now.subtract(const Duration(days: 3)),
      offeredPricePaise: 1000000,
      status: RequestStatus.completed,
      goods: const GoodsDetails(
        goodsType: 'Cotton Bales',
        description: '40 compressed cotton bales',
        weightValue: 4,
        weightUnit: 'tonnes',
        quantity: 40,
        dimensionsText: 'Bales',
        vehicleTypeRequired: 'Open Truck',
        loadingUnloadingNeeded: false,
        handlingInstructions: 'Keep covered',
        photoLabels: [],
      ),
      createdAt: now.subtract(const Duration(days: 6)),
    );
    _negotiations['neg-4'] = NegotiationThread(
      id: 'neg-4',
      requestId: 'req-4',
      driverId: 'drv-1',
      status: NegotiationStatus.accepted,
      currentAmountPaise: 1000000,
      lastActorRole: UserRole.customer,
      updatedAt: now.subtract(const Duration(days: 5)),
      revisions: [
        OfferRevision(
          id: 'off-4',
          negotiationId: 'neg-4',
          requestId: 'req-4',
          driverId: 'drv-1',
          senderId: 'drv-1',
          senderRole: UserRole.driver,
          amountPaise: 1000000,
          revision: 1,
          status: NegotiationStatus.accepted,
          note: 'Accepted ₹10,000',
          createdAt: now.subtract(const Duration(days: 5)),
        ),
      ],
    );
    _bookings['book-2'] = Booking(
      id: 'book-2',
      requestId: 'req-4',
      negotiationId: 'neg-4',
      customerId: 'cust-1',
      driverId: 'drv-1',
      vehicleId: 'veh-1',
      agreedAmountPaise: 1000000,
      confirmedAt: now.subtract(const Duration(days: 5)),
      idempotencyKey: 'seed-book-2',
    );
    _trips['book-2'] = Trip(
      id: 'trip-2',
      bookingId: 'book-2',
      status: RequestStatus.completed,
      updatedAt: now.subtract(const Duration(days: 3)),
      driverArrivingAt: now.subtract(const Duration(days: 5)),
      pickedUpAt: now.subtract(const Duration(days: 4, hours: 18)),
      inTransitAt: now.subtract(const Duration(days: 4, hours: 12)),
      deliveredAt: now.subtract(const Duration(days: 3, hours: 4)),
      completedAt: now.subtract(const Duration(days: 3)),
      proofPhotoLabel: 'POD_Jamnagar_Signed.jpg',
      proofOtpVerified: true,
      proofNotes: 'Delivered intact at Gate 3',
      gpsSharingEnabled: false,
    );
    _payments['pay-1'] = PaymentRecord(
      id: 'pay-1',
      bookingId: 'book-2',
      customerId: 'cust-1',
      driverId: 'drv-1',
      agreedFarePaise: 1000000,
      paidAmountPaise: 1000000,
      refundAmountPaise: 0,
      status: PaymentStatus.paid,
      transactionReference: 'TXN-RZP-20261209-1001',
      platformFeePaise: 50000, // ₹500
      driverPayoutPaise: 950000, // ₹9,500
      invoiceNumber: 'INV-2026-1001',
      lrNumber: 'LR-GJ-1501',
      createdAt: now.subtract(const Duration(days: 3)),
      paidAt: now.subtract(const Duration(days: 3)),
    );

    // Seed verification queue docs for pending driver drv-3
    _documents['doc-1'] = DocumentRecord(
      id: 'doc-1',
      ownerId: 'drv-3',
      ownerName: 'Kiran Parmar',
      docType: DocumentType.licence,
      fileName: 'DL_GJ04_2021003344.pdf',
      status: DocumentStatus.pending,
      createdAt: now.subtract(const Duration(hours: 8)),
    );
    _documents['doc-2'] = DocumentRecord(
      id: 'doc-2',
      ownerId: 'drv-3',
      ownerName: 'Kiran Parmar',
      docType: DocumentType.rc,
      fileName: 'RC_GJ04W2190.pdf',
      status: DocumentStatus.pending,
      createdAt: now.subtract(const Duration(hours: 8)),
    );
    _documents['doc-3'] = DocumentRecord(
      id: 'doc-3',
      ownerId: 'drv-3',
      ownerName: 'Kiran Parmar',
      docType: DocumentType.insurance,
      fileName: 'INS_GJ04W2190.pdf',
      status: DocumentStatus.pending,
      createdAt: now.subtract(const Duration(hours: 8)),
    );

    // Seed Chat messages
    _messages['neg-1'] = [
      ChatMessage(
        id: 'msg-1',
        threadKey: 'neg-1',
        senderId: 'drv-1',
        senderName: 'Ramesh Jadeja',
        senderRole: UserRole.driver,
        body: 'Hello, I am near Shapar GIDC with an 8-tonne open truck and tarpaulin.',
        createdAt: now.subtract(const Duration(minutes: 40)),
      ),
    ];
    _messages['book-1'] = [
      ChatMessage(
        id: 'msg-2',
        threadKey: 'book-1',
        senderId: 'drv-2',
        senderName: 'Mahesh Gohil',
        senderRole: UserRole.driver,
        body: 'Crossed Vadodara bypass, reaching Surat GIDC in ~2 hours.',
        createdAt: now.subtract(const Duration(minutes: 22)),
      ),
    ];

    // Seed Notifications
    _notifications.addAll([
      AppNotification(
        id: 'notif-1',
        userId: 'cust-1',
        title: 'New driver offer',
        body: 'Ramesh Jadeja accepted ₹8,000 for Rajkot → Ahmedabad',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
      AppNotification(
        id: 'notif-2',
        userId: 'cust-1',
        title: 'Counteroffer received',
        body: 'Mahesh Gohil offered ₹9,000 for Rajkot → Ahmedabad',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 25)),
      ),
      AppNotification(
        id: 'notif-3',
        userId: 'drv-1',
        title: 'New open load near Rajkot',
        body: 'Rajkot → Ahmedabad • 5 tonnes • ₹8,000',
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
    ]);

    // Seed Complaint & Audit Log
    _complaints['cmp-1'] = ComplaintRecord(
      id: 'cmp-1',
      reporterId: 'cust-1',
      reporterName: 'Chirag Patel',
      bookingId: 'book-1',
      category: 'ETA Delay',
      description: 'Checking highway toll delay near Bharuch.',
      status: ComplaintStatus.open,
      createdAt: now.subtract(const Duration(hours: 1)),
    );
    _auditLogs.add(
      AuditLogEntry(
        id: 'audit-1',
        actorId: 'adm-1',
        actorRole: UserRole.admin,
        action: 'VERIFY_DRIVER',
        summary: 'Verified driver Ramesh Jadeja (GJ-03-BT-4521)',
        createdAt: now.subtract(const Duration(days: 7)),
      ),
    );
  }
}
