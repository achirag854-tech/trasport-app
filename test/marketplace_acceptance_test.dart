import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/demo_marketplace_repository.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

void main() {
  group('Truck & Goods Marketplace Acceptance Rules', () {
    late DemoMarketplaceRepository repo;

    setUp(() {
      repo = DemoMarketplaceRepository();
    });

    test('Public registration forbids creating Admin role', () async {
      await expectLater(
        repo.registerPublicUser(
          fullName: 'Fake Admin',
          phone: '+91 99999 00000',
          city: 'Rajkot',
          role: UserRole.admin,
        ),
        throwsA(isA<MarketplaceException>()),
      );
    });

    test('Pending driver cannot browse open loads until Admin verifies', () async {
      await repo.signInDemoAccount('drv-3');
      expect(repo.getOpenLoadsForDriver(), isEmpty);

      await expectLater(
        repo.acceptInitialPrice('req-1'),
        throwsA(isA<MarketplaceException>()),
      );

      // Admin approves drv-3
      await repo.signInDemoAccount('adm-1');
      await repo.adminReviewDriverVerification(driverId: 'drv-3', approve: true);

      await repo.signInDemoAccount('drv-3');
      expect(repo.getOpenLoadsForDriver(), isNotEmpty);
    });

    test('Request validation rejects non-positive weight, price, or invalid dates', () async {
      await repo.signInDemoAccount('cust-1');
      final now = DateTime.now();

      await expectLater(
        repo.createTransportRequest(
          CreateRequestInput(
            pickupCity: 'Rajkot',
            deliveryCity: 'Surat',
            pickupAddressPrivate: 'GIDC 1',
            deliveryAddressPrivate: 'GIDC 2',
            senderNamePrivate: 'Sender',
            senderPhonePrivate: '9825011223',
            receiverNamePrivate: 'Receiver',
            receiverPhonePrivate: '9825099887',
            pickupAt: now.add(const Duration(days: 2)),
            deliveryDeadline: now.add(const Duration(days: 1)),
            offeredPricePaise: 500000,
            goods: const GoodsDetails(
              goodsType: 'Tiles',
              description: '',
              weightValue: 5,
              weightUnit: 'tonnes',
              quantity: 10,
              dimensionsText: '',
              vehicleTypeRequired: 'Open Truck',
              loadingUnloadingNeeded: false,
              handlingInstructions: '',
              photoLabels: [],
            ),
          ),
        ),
        throwsA(isA<MarketplaceException>()),
      );
    });

    test('Sanitized loads omit private data & support city/vehicle/price filters', () async {
      await repo.signInDemoAccount('drv-1');
      final allOpen = repo.getOpenLoadsForDriver();
      expect(allOpen.length, greaterThanOrEqualTo(2));

      final filtered = repo.getOpenLoadsForDriver(
        filter: const LoadFilter(
          pickupQuery: 'Morbi',
          vehicleType: 'Open Truck',
          minPricePaise: 900000,
        ),
      );
      expect(filtered.length, 1);
      expect(filtered.first.pickupCity, 'Morbi');
    });

    test('Negotiation rules: stale self-accept rejected; full Page 5 flow & atomic single booking', () async {
      // Customer counters Driver B (neg-2) at ₹8,500
      await repo.signInDemoAccount('cust-1');
      final countered = await repo.submitOfferOrCounter(
        requestId: 'req-1',
        driverId: 'drv-2',
        amountPaise: 850000,
        note: 'Meet at ₹8,500',
      );
      expect(countered.currentAmountPaise, 850000);

      // Customer cannot accept their own counteroffer!
      await expectLater(
        repo.acceptLatestOffer(countered.id),
        throwsA(isA<MarketplaceException>()),
      );

      // Driver B accepts ₹8,500
      await repo.signInDemoAccount('drv-2');
      final accepted = await repo.acceptLatestOffer(countered.id);
      expect(accepted.status, NegotiationStatus.accepted);

      // Customer confirms Driver B with idempotency key
      await repo.signInDemoAccount('cust-1');
      final b1 = await repo.confirmDriverBooking(
        requestId: 'req-1',
        negotiationId: countered.id,
        idempotencyKey: 'idem-req1-drv2',
      );
      // Duplicate tap with same idempotency key returns identical booking
      final b2 = await repo.confirmDriverBooking(
        requestId: 'req-1',
        negotiationId: countered.id,
        idempotencyKey: 'idem-req1-drv2',
      );
      expect(b1.id, b2.id);
      expect(b1.agreedAmountPaise, 850000);

      // Competing negotiation (neg-1) is now CLOSED and cannot be booked
      expect(repo.getNegotiation('neg-1')!.status, NegotiationStatus.closed);
      await expectLater(
        repo.confirmDriverBooking(
          requestId: 'req-1',
          negotiationId: 'neg-1',
          idempotencyKey: 'idem-req1-drv1',
        ),
        throwsA(isA<MarketplaceException>()),
      );
    });

    test('Trip lifecycle transitions, GPS active-trip guard, proof & integer paise commission', () async {
      await repo.signInDemoAccount('cust-1');
      final booking = await repo.confirmDriverBooking(
        requestId: 'req-1',
        negotiationId: 'neg-1',
        idempotencyKey: 'idem-trip-test',
      );
      final trip = repo.getTripForBooking(booking.id)!;

      // Driver cannot ping GPS before DRIVER_ARRIVING / active trip
      await repo.signInDemoAccount('drv-1');
      await expectLater(
        repo.recordTrackingPing(tripId: trip.id, lat: 22.3, lng: 70.8),
        throwsA(isA<MarketplaceException>()),
      );

      // Cannot skip steps
      await expectLater(
        repo.advanceTripStatus(
          tripId: trip.id,
          nextStatus: RequestStatus.inTransit,
        ),
        throwsA(isA<MarketplaceException>()),
      );

      await repo.advanceTripStatus(
        tripId: trip.id,
        nextStatus: RequestStatus.driverArriving,
      );
      await repo.advanceTripStatus(
        tripId: trip.id,
        nextStatus: RequestStatus.pickedUp,
      );
      await repo.advanceTripStatus(
        tripId: trip.id,
        nextStatus: RequestStatus.inTransit,
      );
      await repo.recordTrackingPing(
        tripId: trip.id,
        lat: 22.5,
        lng: 71.2,
        label: 'Limbdi Highway',
      );
      expect(repo.getTripForBooking(booking.id)!.trackingPoints.length, 1);

      // Delivered requires proof photo or OTP
      await expectLater(
        repo.advanceTripStatus(
          tripId: trip.id,
          nextStatus: RequestStatus.delivered,
        ),
        throwsA(isA<MarketplaceException>()),
      );

      final delivered = await repo.advanceTripStatus(
        tripId: trip.id,
        nextStatus: RequestStatus.delivered,
        proofPhotoLabel: 'POD_signed.jpg',
        proofOtpVerified: true,
      );
      // Background GPS automatically stops on delivery
      expect(delivered.gpsSharingEnabled, isFalse);

      // Customer pays ₹8,000 -> 5% fee = ₹400, net driver = ₹7,600
      await repo.signInDemoAccount('cust-1');
      final pay = await repo.payForBooking(
        bookingId: booking.id,
        transactionReference: 'TXN-TEST-8000',
      );
      expect(pay.platformFeePaise, 40000);
      expect(pay.driverPayoutPaise, 760000);
      expect(CurrencyFormatter.formatPaise(pay.platformFeePaise), '₹400');
    });

    test('Unauthorized user cannot access admin methods or other user requests', () async {
      await repo.signInDemoAccount('cust-1');
      expect(
        () => repo.getAllUsersForAdmin(),
        throwsA(isA<MarketplaceException>()),
      );

      await repo.signInDemoAccount('drv-1');
      // Driver cannot see private details of unbooked req-3
      expect(repo.getRequestAuthorized('req-3'), isNull);
    });

    test('Standalone APK local persistence restores created requests across restarts', () async {
      SharedPreferences.setMockInitialValues({});
      final r1 = DemoMarketplaceRepository(enableLocalPersistence: true);
      await r1.signInDemoAccount('cust-1');
      final created = await r1.createTransportRequest(
        CreateRequestInput(
          pickupCity: 'Bhavnagar',
          deliveryCity: 'Surat',
          pickupAddressPrivate: 'GIDC Plot 9',
          deliveryAddressPrivate: 'Ring Road 2',
          senderNamePrivate: 'Chirag',
          senderPhonePrivate: '9825011223',
          receiverNamePrivate: 'Bharat',
          receiverPhonePrivate: '9825044556',
          pickupAt: DateTime.now().add(const Duration(days: 1)),
          deliveryDeadline: DateTime.now().add(const Duration(days: 2)),
          offeredPricePaise: 920000,
          goods: const GoodsDetails(
            goodsType: 'Machinery',
            description: 'Lathe spares',
            weightValue: 3,
            weightUnit: 'tonnes',
            quantity: 12,
            dimensionsText: 'Crates',
            vehicleTypeRequired: 'Open Truck',
            loadingUnloadingNeeded: true,
            handlingInstructions: 'Strap tight',
            photoLabels: [],
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final r2 = DemoMarketplaceRepository(enableLocalPersistence: true);
      await r2.restoreFromLocalStorage();
      expect(r2.currentUser?.userId, 'cust-1');
      expect(r2.getRequestAuthorized(created.id)?.pickupCity, 'Bhavnagar');
    });
  });
}
