import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  bool _paying = false;

  Future<void> _payBooking(Booking booking) async {
    final repo = RepositoryScope.of(context);
    setState(() => _paying = true);
    try {
      final ref = 'TXN-RZP-${DateTime.now().millisecondsSinceEpoch}';
      final record = await repo.payForBooking(
        bookingId: booking.id,
        transactionReference: ref,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text(
              'Payment recorded! Receipt ${record.invoiceNumber} ready.',
            ),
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
      if (mounted) setState(() => _paying = false);
    }
  }

  void _showReceiptDialog(PaymentRecord p, String routeLabel) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Receipt & LR / Bilty Summary'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Route: $routeLabel',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const Divider(),
            Text('Invoice No: ${p.invoiceNumber}'),
            Text('LR / Bilty No: ${p.lrNumber}'),
            Text('Transaction Ref: ${p.transactionReference}'),
            const SizedBox(height: 8),
            Text('Agreed Fare: ${CurrencyFormatter.formatPaise(p.agreedFarePaise)}'),
            Text(
                'Platform Fee (5% illustrative): ${CurrencyFormatter.formatPaise(p.platformFeePaise)}'),
            Text(
                'Driver Amount (before taxes): ${CurrencyFormatter.formatPaise(p.driverPayoutPaise)}'),
            const SizedBox(height: 8),
            const Text(
              'Note: LR/Bilty is a transport consignment record and is not automatically a tax invoice or GST e-way bill.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final bookings = repo.getBookingsForCurrentUser();
    final payments = repo.getPaymentsForCurrentUser();

    final unpaidBookings = bookings
        .where((b) => repo.getPaymentForBooking(b.id) == null)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.payments)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (unpaidBookings.isNotEmpty &&
              repo.currentUser?.role == UserRole.customer) ...[
            const Text(
              'Amount Due',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final b in unpaidBookings) ...[
              Builder(
                builder: (context) {
                  final req = repo.getRequestAuthorized(b.requestId);
                  return Card(
                    color: AppColors.primaryBlueSoft,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  req?.routeLabel ?? 'Booking ${b.id}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Amount due: ${CurrencyFormatter.formatPaise(b.agreedAmountPaise)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed: _paying ? null : () => _payBooking(b),
                            child: const Text('Pay Now'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 12),
          ],
          const Text(
            'Payment History & Receipts',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (payments.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No completed payments yet.'),
              ),
            )
          else
            for (final p in payments) ...[
              Builder(
                builder: (context) {
                  final b = repo.getBookingById(p.bookingId);
                  final req = b == null
                      ? null
                      : repo.getRequestAuthorized(b.requestId);
                  final route = req?.routeLabel ?? p.bookingId;
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      title: Text(
                        '$route • ${CurrencyFormatter.formatPaise(p.paidAmountPaise)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${p.invoiceNumber} • ${p.lrNumber}\nRef: ${p.transactionReference}',
                      ),
                      trailing: StatusPill.success(p.status.name.toUpperCase()),
                      onTap: () => _showReceiptDialog(p, route),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}
