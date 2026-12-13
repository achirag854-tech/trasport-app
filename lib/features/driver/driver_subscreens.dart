import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/offers/negotiation_screen.dart';
import 'package:chiragtimepass/features/tracking/tracking_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class MyOffersScreen extends StatelessWidget {
  const MyOffersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final driverId = repo.currentUser!.userId;
    final offers = repo.getNegotiationsForDriver(driverId);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myOffers)),
      body: AsyncStateView(
        isLoading: false,
        isEmpty: offers.isEmpty,
        emptyTitle: 'No offers sent yet',
        emptySubtitle: 'Browse open loads and tap Accept Price or Change Price.',
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: offers.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final neg = offers[index];
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                title: Text(
                  'Offer ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  'Status: ${neg.status.name.toUpperCase()} • ${neg.revisions.length} revision(s)',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NegotiationScreen(negotiationId: neg.id),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class MyTripsScreen extends StatelessWidget {
  const MyTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final bookings = repo.getBookingsForCurrentUser();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myTrips)),
      body: AsyncStateView(
        isLoading: false,
        isEmpty: bookings.isEmpty,
        emptyTitle: 'No trips assigned yet',
        emptySubtitle: 'Confirmed bookings will appear here.',
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: bookings.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final b = bookings[index];
            final req = repo.getRequestAuthorized(b.requestId);
            final trip = repo.getTripForBooking(b.id);
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                title: Text(
                  req?.routeLabel ?? 'Booked Trip',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${req?.goods.goodsType ?? 'Goods'} • ${trip?.status.code.replaceAll('_', ' ') ?? 'BOOKED'}',
                ),
                trailing: Text(
                  CurrencyFormatter.formatPaise(b.agreedAmountPaise),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryBlue,
                  ),
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TrackingScreen(bookingId: b.id),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class DriverEarningsScreen extends StatelessWidget {
  const DriverEarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final payments = repo.getPaymentsForCurrentUser();
    final totalNet = payments.fold<int>(0, (s, p) => s + p.driverPayoutPaise);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.earnings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.successGreenSoft,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Net Driver Earnings (before taxes)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    CurrencyFormatter.formatPaise(totalNet),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.successGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (payments.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Completed & paid trip payouts appear here.'),
              ),
            )
          else
            for (final p in payments) ...[
              Card(
                child: ListTile(
                  title: Text(
                    'Net Payout: ${CurrencyFormatter.formatPaise(p.driverPayoutPaise)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    'Agreed Fare ${CurrencyFormatter.formatPaise(p.agreedFarePaise)} • Platform fee ${CurrencyFormatter.formatPaise(p.platformFeePaise)} • Ref ${p.transactionReference}',
                  ),
                  trailing: StatusPill.success(p.status.name.toUpperCase()),
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class MyTruckScreen extends StatefulWidget {
  const MyTruckScreen({super.key});

  @override
  State<MyTruckScreen> createState() => _MyTruckScreenState();
}

class _MyTruckScreenState extends State<MyTruckScreen> {
  final _licenceCtrl = TextEditingController();
  final _regCtrl = TextEditingController();
  final _capCtrl = TextEditingController();
  String _vehicleType = 'Open Truck';
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _licenceCtrl.dispose();
    _regCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final uid = repo.currentUser!.userId;
    final driver = repo.getDriverProfile(uid);
    final vehicle = repo.getPrimaryVehicleForDriver(uid);

    if (!_initialized) {
      _licenceCtrl.text = driver?.licenceNumber ?? '';
      _regCtrl.text = vehicle?.registrationNumber ?? '';
      _capCtrl.text = (vehicle?.capacityTonnes ?? 5.0).toString();
      _vehicleType = vehicle?.vehicleType ?? 'Open Truck';
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myTruck)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Verification Status',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          driver?.verificationStatus.name.toUpperCase() ?? 'PENDING',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (driver?.isVerified ?? false)
                    StatusPill.success(l10n.verifiedDriver, icon: Icons.verified)
                  else
                    StatusPill.warning('PENDING'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _licenceCtrl,
            decoration: const InputDecoration(labelText: 'Driving Licence Number *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _regCtrl,
            decoration: const InputDecoration(labelText: 'Truck Registration Number *'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _vehicleType,
                  decoration: const InputDecoration(labelText: 'Truck Type'),
                  items: const [
                    DropdownMenuItem(value: 'Open Truck', child: Text('Open Truck')),
                    DropdownMenuItem(
                        value: 'Container 14ft', child: Text('Container 14ft')),
                    DropdownMenuItem(
                        value: 'Mini Truck (Eicher)', child: Text('Mini Truck (Eicher)')),
                    DropdownMenuItem(value: 'Trailer 18T', child: Text('Trailer 18T')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _vehicleType = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _capCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Tonnes'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _saving
                ? null
                : () async {
                    if (_licenceCtrl.text.trim().isEmpty ||
                        _regCtrl.text.trim().isEmpty) {
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      await repo.submitDriverVerificationDocs(
                        licenceNumber: _licenceCtrl.text,
                        registrationNumber: _regCtrl.text,
                        vehicleType: _vehicleType,
                        capacityTonnes: double.tryParse(_capCtrl.text) ?? 5.0,
                        rcDocName: 'RC_${_regCtrl.text.trim()}.pdf',
                        insuranceDocName: 'INS_${_regCtrl.text.trim()}.pdf',
                        permitDocName: 'PERMIT_${_regCtrl.text.trim()}.pdf',
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppColors.successGreen,
                            content: Text('Documents submitted for admin review.'),
                          ),
                        );
                      }
                    } on MarketplaceException catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.destructiveRed,
                            content: Text(e.message),
                          ),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Submit RC, Insurance & Permit'),
          ),
        ],
      ),
    );
  }
}
