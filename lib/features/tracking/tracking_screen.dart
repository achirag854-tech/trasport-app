import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/chat/chat_list_screen.dart';
import 'package:chiragtimepass/features/payments/payments_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  bool _busy = false;
  int _selectedRating = 5;
  final _reviewCtrl = TextEditingController();

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

  RequestStatus? _nextDriverStep(RequestStatus current) => switch (current) {
        RequestStatus.booked => RequestStatus.driverArriving,
        RequestStatus.driverArriving => RequestStatus.pickedUp,
        RequestStatus.pickedUp => RequestStatus.inTransit,
        RequestStatus.inTransit => RequestStatus.delivered,
        RequestStatus.delivered => RequestStatus.completed,
        _ => null,
      };

  String _nextStepLabel(RequestStatus next) => switch (next) {
        RequestStatus.driverArriving => 'Start Navigating to Pickup',
        RequestStatus.pickedUp => 'Confirm Loading (Picked Up)',
        RequestStatus.inTransit => 'Start Trip (In Transit)',
        RequestStatus.delivered => 'Upload Proof & Mark Delivered',
        RequestStatus.completed => 'Complete Trip',
        _ => next.code,
      };

  Future<void> _advanceTrip(Trip trip) async {
    final next = _nextDriverStep(trip.status);
    if (next == null) return;

    String? proofPhoto;
    bool otpVerified = false;
    String? notes;

    if (next == RequestStatus.delivered) {
      final notesCtrl = TextEditingController();
      bool attachPhoto = true;
      bool verifyOtp = true;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) => AlertDialog(
            title: const Text('Delivery Proof'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: attachPhoto,
                  onChanged: (v) => setModalState(() => attachPhoto = v ?? false),
                  title: const Text('Attach signed POD photo'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: verifyOtp,
                  onChanged: (v) => setModalState(() => verifyOtp = v ?? false),
                  title: const Text('Receiver delivery OTP verified'),
                ),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Delivery note (optional)',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.successGreen,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Confirm Delivery'),
              ),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      if (attachPhoto) proofPhoto = 'POD_${widget.bookingId}.jpg';
      otpVerified = verifyOtp;
      notes = notesCtrl.text.trim();
    }

    setState(() => _busy = true);
    try {
      await RepositoryScope.of(context).advanceTripStatus(
        tripId: trip.id,
        nextStatus: next,
        notes: notes,
        proofPhotoLabel: proofPhoto,
        proofOtpVerified: otpVerified,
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openHelpDialog(String bookingId) async {
    final descCtrl = TextEditingController();
    String category = 'Delivery Delay';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Help & Report Issue'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(
                      value: 'Delivery Delay', child: Text('Delivery Delay')),
                  DropdownMenuItem(
                      value: 'Damaged Goods', child: Text('Damaged Goods')),
                  DropdownMenuItem(
                      value: 'Payment Dispute', child: Text('Payment Dispute')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => category = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Describe the issue'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await RepositoryScope.of(context).fileComplaint(
        bookingId: bookingId,
        category: category,
        description: descCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('Support ticket submitted to admin.'),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;
    final booking = repo.getBookingById(widget.bookingId);
    final trip = booking == null ? null : repo.getTripForBooking(booking.id);
    final req = booking == null ? null : repo.getRequestAuthorized(booking.requestId);

    if (booking == null || trip == null || req == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.trackGoods)),
        body: const AsyncStateView(
          isLoading: false,
          errorMessage: 'Trip not found or unauthorized.',
          child: SizedBox.shrink(),
        ),
      );
    }

    final isDriver = user.role == UserRole.driver && booking.driverId == user.userId;
    final isCustomer =
        user.role == UserRole.customer && booking.customerId == user.userId;
    final nextDriverStep = isDriver ? _nextDriverStep(trip.status) : null;
    final existingReview = repo.getReviewForBooking(booking.id);
    final driverProfile = repo.getProfile(booking.driverId);

    final steps = [
      (RequestStatus.booked, 'Booked', booking.confirmedAt),
      (RequestStatus.driverArriving, 'Driver Arriving', trip.driverArrivingAt),
      (RequestStatus.pickedUp, 'Picked Up', trip.pickedUpAt),
      (RequestStatus.inTransit, 'In Transit', trip.inTransitAt),
      (RequestStatus.delivered, 'Delivered', trip.deliveredAt),
      (RequestStatus.completed, 'Completed', trip.completedAt),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(req.routeLabel),
        actions: [
          TextButton.icon(
            onPressed: () => _openHelpDialog(booking.id),
            icon: const Icon(Icons.help_outline),
            label: Text(l10n.help),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Map & GPS live card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.map_outlined, color: AppColors.primaryBlue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${req.pickupCity} → ${req.deliveryCity}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (trip.gpsSharingEnabled)
                        StatusPill.success('GPS LIVE', icon: Icons.gps_fixed)
                      else
                        StatusPill.primary(
                          trip.status.allowsGpsTracking ? 'GPS PAUSED' : 'GPS STOPPED',
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Latest Location: ${trip.trackingPoints.isNotEmpty ? (trip.trackingPoints.last.label ?? '${trip.trackingPoints.last.lat.toStringAsFixed(3)}, ${trip.trackingPoints.last.lng.toStringAsFixed(3)}') : 'Waiting for active trip GPS'}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Agreed Fare: ${CurrencyFormatter.formatPaise(booking.agreedAmountPaise)} • Driver: ${driverProfile?.fullName ?? ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isDriver && trip.status.allowsGpsTracking) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => repo.setTripGpsSharing(
                              tripId: trip.id,
                              enabled: !trip.gpsSharingEnabled,
                            ),
                            icon: Icon(trip.gpsSharingEnabled
                                ? Icons.location_off_outlined
                                : Icons.my_location),
                            label: Text(trip.gpsSharingEnabled
                                ? 'Pause GPS'
                                : 'Share Live GPS'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => repo.recordTrackingPing(
                              tripId: trip.id,
                              lat: 21.7051,
                              lng: 72.9959,
                              label: 'Highway Checkpoint (${DateFormatter.timeOnly(DateTime.now())})',
                            ),
                            icon: const Icon(Icons.add_location_outlined),
                            label: const Text('Send GPS Ping'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Confirmed participant private address details
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pickup & Delivery Contacts',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text('Pickup: ${req.pickupAddressPrivate}'),
                  Text('Sender: ${req.senderNamePrivate} (${req.senderPhonePrivate})'),
                  const Divider(height: 16),
                  Text('Delivery: ${req.deliveryAddressPrivate}'),
                  Text(
                      'Receiver: ${req.receiverNamePrivate} (${req.receiverPhonePrivate})'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChatThreadScreen(
                                  threadKey: booking.id,
                                  title: 'Trip Chat • ${req.routeLabel}',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.chat_outlined),
                          label: Text(l10n.chat),
                        ),
                      ),
                      if (isCustomer) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) => const PaymentsScreen()),
                              );
                            },
                            icon: const Icon(Icons.payments_outlined),
                            label: Text(l10n.payment),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Status timeline
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Delivery Timeline',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (trip.status == RequestStatus.cancelled)
                    StatusPill.danger(
                      'CANCELLED: ${trip.cancellationReason ?? 'Cancelled'}',
                    )
                  else
                    for (final item in steps)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          item.$3 != null || trip.status == item.$1
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: item.$3 != null || trip.status == item.$1
                              ? AppColors.successGreen
                              : AppColors.textSecondary,
                        ),
                        title: Text(
                          item.$2,
                          style: TextStyle(
                            fontWeight: trip.status == item.$1
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                        trailing: Text(
                          item.$3 != null ? DateFormatter.shortDateTime(item.$3!) : '-',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  if (trip.proofPhotoLabel != null || trip.proofOtpVerified) ...[
                    const Divider(height: 16),
                    Text(
                      'Proof of Delivery: ${trip.proofPhotoLabel ?? ''} ${trip.proofOtpVerified ? '• OTP Verified' : ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.successGreen,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (isCustomer &&
              (trip.status == RequestStatus.delivered ||
                  trip.status == RequestStatus.completed) &&
              existingReview == null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rate Driver Service',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (var s = 1; s <= 5; s++)
                          IconButton(
                            onPressed: () => setState(() => _selectedRating = s),
                            icon: Icon(
                              s <= _selectedRating
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: AppColors.warningAmber,
                              size: 32,
                            ),
                          ),
                      ],
                    ),
                    TextField(
                      controller: _reviewCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Share delivery feedback',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () async {
                        await repo.submitReview(
                          bookingId: booking.id,
                          rating: _selectedRating,
                          comment: _reviewCtrl.text,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.successGreen,
                              content: Text('Thank you for your rating!'),
                            ),
                          );
                        }
                      },
                      child: const Text('Submit Rating'),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (existingReview != null) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.star_rounded, color: AppColors.warningAmber),
                title: Text('Rated ${existingReview.rating}/5'),
                subtitle: Text(existingReview.comment),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: nextDriverStep == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceWhite,
                  border: Border(top: BorderSide(color: AppColors.borderSubtle)),
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: nextDriverStep == RequestStatus.delivered ||
                            nextDriverStep == RequestStatus.completed
                        ? AppColors.successGreen
                        : AppColors.primaryBlue,
                  ),
                  onPressed: _busy ? null : () => _advanceTrip(trip),
                  child: Text(_nextStepLabel(nextDriverStep)),
                ),
              ),
            ),
    );
  }
}
