import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/chat/chat_list_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

/// Shared structured negotiation screen matching Specification Section 5:
/// - Header: route & participant
/// - Conversation: immutable offer revisions with large INR amounts, sender, time, status
/// - Bottom actions: Accept latest offer, Change Price, Decline (plus Confirm Driver for customer)
/// - Text chat is separate from binding structured offers
class NegotiationScreen extends StatefulWidget {
  const NegotiationScreen({super.key, required this.negotiationId});

  final String negotiationId;

  @override
  State<NegotiationScreen> createState() => _NegotiationScreenState();
}

class _NegotiationScreenState extends State<NegotiationScreen> {
  bool _busy = false;

  Future<void> _acceptOffer() async {
    setState(() => _busy = true);
    try {
      await RepositoryScope.of(context).acceptLatestOffer(widget.negotiationId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('Latest offer accepted!'),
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _counterOffer(NegotiationThread neg) async {
    final priceCtrl = TextEditingController(
      text: (neg.currentAmountPaise ~/ 100).toString(),
    );
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'New price in INR',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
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
            child: const Text('Send Counteroffer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final paise = CurrencyFormatter.parseRupeesToPaise(priceCtrl.text);
    if (paise == null) return;

    setState(() => _busy = true);
    try {
      await RepositoryScope.of(context).submitOfferOrCounter(
        requestId: neg.requestId,
        driverId: neg.driverId,
        amountPaise: paise,
        note: noteCtrl.text.trim(),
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

  Future<void> _decline() async {
    setState(() => _busy = true);
    try {
      await RepositoryScope.of(context).declineNegotiation(widget.negotiationId);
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

  Future<void> _confirmDriverBooking(NegotiationThread neg, String driverName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Booking'),
        content: Text(
          'Confirm $driverName at final agreed price ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)}?\n\nFinal price cannot change after confirmation.',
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
    setState(() => _busy = true);
    try {
      await RepositoryScope.of(context).confirmDriverBooking(
        requestId: neg.requestId,
        negotiationId: neg.id,
        idempotencyKey: 'neg-confirm-${neg.id}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('Booking confirmed!'),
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;
    final neg = repo.getNegotiation(widget.negotiationId);

    if (neg == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Price Negotiation')),
        body: const AsyncStateView(
          isLoading: false,
          errorMessage: 'Negotiation not found or unauthorized.',
          child: SizedBox.shrink(),
        ),
      );
    }

    final driverName = repo.getProfile(neg.driverId)?.fullName ?? 'Driver';
    final booking = repo.getBookingForRequest(neg.requestId);
    final canAct = neg.status == NegotiationStatus.pending ||
        neg.status == NegotiationStatus.countered;
    final canAccept = neg.canAcceptBy(user.role);
    final canConfirm = user.role == UserRole.customer &&
        booking == null &&
        neg.status != NegotiationStatus.declined &&
        neg.status != NegotiationStatus.closed;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(driverName, style: const TextStyle(fontSize: 17)),
            Text(
              'Current: ${CurrencyFormatter.formatPaise(neg.currentAmountPaise)} • ${neg.status.name.toUpperCase()}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatThreadScreen(
                    threadKey: neg.id,
                    title: 'Chat • $driverName',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.chat_outlined),
            label: Text(l10n.chat),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: neg.revisions.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final rev = neg.revisions[index];
          final isMe = rev.senderId == user.userId;
          return Align(
            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Card(
                color: isMe ? AppColors.primaryBlueSoft : AppColors.surfaceWhite,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            rev.senderRole == UserRole.customer
                                ? 'Customer'
                                : driverName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            'Rev #${rev.revision} • ${rev.status.name.toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        CurrencyFormatter.formatPaise(rev.amountPaise),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      if (rev.note.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(rev.note, style: const TextStyle(fontSize: 13)),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        DateFormatter.shortDateTime(rev.createdAt),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(
            color: AppColors.surfaceWhite,
            border: Border(top: BorderSide(color: AppColors.borderSubtle)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canAct)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.destructiveRed,
                          side: const BorderSide(color: AppColors.destructiveRed),
                        ),
                        onPressed: _busy ? null : _decline,
                        child: Text(l10n.decline),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _counterOffer(neg),
                        child: Text(l10n.changePrice),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                        ),
                        onPressed: (_busy || !canAccept) ? null : _acceptOffer,
                        child: Text(l10n.accept),
                      ),
                    ),
                  ],
                ),
              if (canConfirm) ...[
                if (canAct) const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.successGreen,
                    ),
                    onPressed:
                        _busy ? null : () => _confirmDriverBooking(neg, driverName),
                    icon: const Icon(Icons.verified_outlined),
                    label: Text(
                      '${l10n.confirmDriver} (${CurrencyFormatter.formatPaise(neg.currentAmountPaise)})',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
