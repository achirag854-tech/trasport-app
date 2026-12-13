import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/offers/negotiation_screen.dart';
import 'package:chiragtimepass/features/payments/payments_screen.dart';
import 'package:chiragtimepass/features/tracking/tracking_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class RequestDetailScreen extends StatefulWidget {
  const RequestDetailScreen({super.key, required this.requestId});

  final String requestId;

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  bool _confirming = false;

  Future<void> _confirmDriver(
    NegotiationThread neg,
    String driverName,
  ) async {
    final repo = RepositoryScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Driver & Price'),
        content: Text(
          'Confirm $driverName at ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)}?\n\nOther driver offers will be closed automatically and exact pickup/delivery details will be shared with $driverName.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.successGreen),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm Booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _confirming = true);
    try {
      await repo.confirmDriverBooking(
        requestId: widget.requestId,
        negotiationId: neg.id,
        idempotencyKey: 'confirm-${widget.requestId}-${neg.id}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('Booking confirmed! Driver has been notified.'),
          ),
        );
      }
    } on MarketplaceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.destructiveRed,
            content: Text(e.message),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _cancelRequest() async {
    final ctrl = TextEditingController(text: 'Schedule changed');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Request'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Cancellation reason'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Back'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.destructiveRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await RepositoryScope.of(context).cancelBookingOrRequest(
        requestId: widget.requestId,
        reason: ctrl.text,
      );
    } on MarketplaceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.destructiveRed,
            content: Text(e.message),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final req = repo.getRequestAuthorized(widget.requestId);

    if (req == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Request Detail')),
        body: const AsyncStateView(
          isLoading: false,
          errorMessage: 'Request not found or you do not have access.',
          child: SizedBox.shrink(),
        ),
      );
    }

    final negotiations = repo.getNegotiationsForRequest(req.id);
    final booking = repo.getBookingForRequest(req.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(req.routeLabel),
        actions: [
          if (req.status == RequestStatus.open ||
              req.status == RequestStatus.booked ||
              req.status == RequestStatus.driverArriving)
            TextButton(
              onPressed: _cancelRequest,
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.destructiveRed),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${req.goods.goodsType} • ${req.goods.formattedWeight}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatPaise(
                          booking?.agreedAmountPaise ?? req.offeredPricePaise,
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  StatusPill.primary(req.status.code.replaceAll('_', ' ')),
                  const Divider(height: 20),
                  Text('Truck: ${req.goods.vehicleTypeRequired}'),
                  Text('Quantity: ${req.goods.quantity} (${req.goods.dimensionsText})'),
                  Text('Pickup: ${DateFormatter.shortDateTime(req.pickupAt)}'),
                  Text('Deadline: ${DateFormatter.shortDateTime(req.deliveryDeadline)}'),
                  if (req.goods.handlingInstructions.isNotEmpty)
                    Text('Handling: ${req.goods.handlingInstructions}'),
                  const Divider(height: 20),
                  Text('From: ${req.pickupAddressPrivate}'),
                  Text('To: ${req.deliveryAddressPrivate}'),
                  Text('Sender: ${req.senderNamePrivate} (${req.senderPhonePrivate})'),
                  Text('Receiver: ${req.receiverNamePrivate} (${req.receiverPhonePrivate})'),
                ],
              ),
            ),
          ),
          if (booking != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TrackingScreen(bookingId: booking.id),
                        ),
                      );
                    },
                    icon: const Icon(Icons.location_on_outlined),
                    label: Text(l10n.trackGoods),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PaymentsScreen()),
                      );
                    },
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(l10n.payment),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            '${l10n.driverOffers} (${negotiations.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (negotiations.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Waiting for verified drivers to respond to this load.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            for (final neg in negotiations) ...[
              _DriverOfferCard(
                negotiation: neg,
                requestStatus: req.status,
                busy: _confirming,
                onNegotiate: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NegotiationScreen(negotiationId: neg.id),
                    ),
                  );
                },
                onConfirm: () {
                  final driverName =
                      repo.getProfile(neg.driverId)?.fullName ?? 'Driver';
                  _confirmDriver(neg, driverName);
                },
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _DriverOfferCard extends StatelessWidget {
  const _DriverOfferCard({
    required this.negotiation,
    required this.requestStatus,
    required this.busy,
    required this.onNegotiate,
    required this.onConfirm,
  });

  final NegotiationThread negotiation;
  final RequestStatus requestStatus;
  final bool busy;
  final VoidCallback onNegotiate;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final repo = RepositoryScope.of(context);
    final driverProfile = repo.getProfile(negotiation.driverId);
    final driverInfo = repo.getDriverProfile(negotiation.driverId);
    final vehicle = repo.getPrimaryVehicleForDriver(negotiation.driverId);
    final canBook = requestStatus == RequestStatus.open &&
        negotiation.status != NegotiationStatus.declined &&
        negotiation.status != NegotiationStatus.closed;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        driverProfile?.fullName ?? 'Verified Driver',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${vehicle?.vehicleType ?? 'Truck'} (${vehicle?.capacityTonnes ?? 0}T) • ★ ${driverInfo?.ratingAvg.toStringAsFixed(1) ?? '5.0'} (${driverInfo?.completedTrips ?? 0} trips)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  CurrencyFormatter.formatPaise(negotiation.currentAmountPaise),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Status: ${negotiation.status.name.toUpperCase()} • ${negotiation.revisions.length} revision(s)',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onNegotiate,
                    child: const Text('Negotiate / History'),
                  ),
                ),
                if (canBook) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.successGreen,
                      ),
                      onPressed: busy ? null : onConfirm,
                      child: const Text('Confirm Driver'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
