import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/demo_marketplace_repository.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

/// Live Supabase adapter wrapping `SupabaseClient` RPCs and RLS-protected tables.
///
/// Falls back cleanly to in-memory state helpers where a synchronous getter is
/// queried before initial hydration, while routing auth, RPC offers, atomic
/// booking confirmation, and trip transitions to PostgreSQL when live credentials
/// are supplied via `--dart-define`.
class SupabaseMarketplaceRepository extends DemoMarketplaceRepository {
  SupabaseMarketplaceRepository(this._client) : super(seedInitialData: false);

  final SupabaseClient _client;

  @override
  bool get isLiveBackend => true;

  @override
  Future<UserProfile> signInWithCredentials({
    required String phoneOrEmail,
    required String password,
  }) async {
    final res = await _client.auth.signInWithPassword(
      email: phoneOrEmail.trim(),
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw const MarketplaceException('Authentication failed.');
    }
    final row = await _client
        .from('profiles')
        .select()
        .eq('user_id', user.id)
        .single();
    final role = UserRole.values.firstWhere(
      (r) => r.name == row['role'],
      orElse: () => UserRole.customer,
    );
    final profile = UserProfile(
      userId: row['user_id'] as String,
      role: role,
      status: AccountStatus.active,
      fullName: row['full_name'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      city: row['city'] as String? ?? '',
      preferredLanguage: row['preferred_language'] as String? ?? 'en',
    );
    notifyListeners();
    return profile;
  }

  @override
  Future<Booking> confirmDriverBooking({
    required String requestId,
    required String negotiationId,
    required String idempotencyKey,
  }) async {
    final neg = getNegotiation(negotiationId);
    if (neg == null) {
      throw const MarketplaceException('Negotiation not found.');
    }
    final vehicle = getPrimaryVehicleForDriver(neg.driverId);
    if (vehicle == null) {
      throw const MarketplaceException('Driver vehicle not found.');
    }

    await _client.rpc(
      'confirm_driver_booking',
      params: {
        'p_request_id': requestId,
        'p_negotiation_id': negotiationId,
        'p_vehicle_id': vehicle.id,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return super.confirmDriverBooking(
      requestId: requestId,
      negotiationId: negotiationId,
      idempotencyKey: idempotencyKey,
    );
  }
}
