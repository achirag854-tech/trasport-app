import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/driver/driver_subscreens.dart';
import 'package:chiragtimepass/features/offers/negotiation_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class LoadsScreen extends StatefulWidget {
  const LoadsScreen({super.key});

  @override
  State<LoadsScreen> createState() => _LoadsScreenState();
}

class _LoadsScreenState extends State<LoadsScreen> {
  final _pickupCtrl = TextEditingController();
  final _deliveryCtrl = TextEditingController();
  final _minPriceCtrl = TextEditingController();
  String _vehicleFilter = 'All';

  @override
  void dispose() {
    _pickupCtrl.dispose();
    _deliveryCtrl.dispose();
    _minPriceCtrl.dispose();
    super.dispose();
  }

  LoadFilter get _currentFilter => LoadFilter(
        pickupQuery: _pickupCtrl.text.trim(),
        deliveryQuery: _deliveryCtrl.text.trim(),
        vehicleType: _vehicleFilter == 'All' ? null : _vehicleFilter,
        minPricePaise: CurrencyFormatter.parseRupeesToPaise(_minPriceCtrl.text),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;
    final driver = repo.getDriverProfile(user.userId);
    final isVerified = driver?.isVerified ?? false;

    if (!isVerified) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.findLoadsTitle)),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 56,
                  color: AppColors.warningAmber,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.verificationPending,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Only verified drivers with approved truck documents can browse open loads and send offers.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyTruckScreen()),
                    );
                  },
                  child: Text(l10n.myTruck),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final loads = repo.getOpenLoadsForDriver(filter: _currentFilter);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.findLoadsTitle)),
      body: Column(
        children: [
          Container(
            color: AppColors.surfaceWhite,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pickupCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Pickup city',
                          prefixIcon: Icon(Icons.trip_origin, size: 18),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _deliveryCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Delivery city',
                          prefixIcon: Icon(Icons.flag_outlined, size: 18),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _vehicleFilter,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Truck type',
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(value: 'All', child: Text('All trucks')),
                          DropdownMenuItem(
                              value: 'Open Truck', child: Text('Open Truck')),
                          DropdownMenuItem(
                              value: 'Container 14ft', child: Text('Container 14ft')),
                          DropdownMenuItem(
                              value: 'Mini Truck (Eicher)',
                              child: Text('Mini Truck')),
                          DropdownMenuItem(
                              value: 'Trailer 18T', child: Text('Trailer 18T')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _vehicleFilter = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 130,
                      child: TextField(
                        controller: _minPriceCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Min ₹',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncStateView(
              isLoading: false,
              isEmpty: loads.isEmpty,
              emptyTitle: 'No matching open loads',
              emptySubtitle: 'Try clearing city or price filters.',
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: loads.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final load = loads[index];
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => LoadDetailScreen(load: load),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    load.routeLabel,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.formatPaise(
                                      load.offeredPricePaise),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${load.goods.goodsType} • ${load.goods.formattedWeight} • ${load.goods.vehicleTypeRequired}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Pickup: ${DateFormatter.shortDate(load.pickupAt)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  l10n.viewLoad,
                                  style: const TextStyle(
                                    color: AppColors.primaryBlue,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LoadDetailScreen extends StatefulWidget {
  const LoadDetailScreen({super.key, required this.load});

  final PublicLoadSummary load;

  @override
  State<LoadDetailScreen> createState() => _LoadDetailScreenState();
}

class _LoadDetailScreenState extends State<LoadDetailScreen> {
  bool _busy = false;

  Future<void> _acceptOfferedPrice() async {
    final repo = RepositoryScope.of(context);
    setState(() => _busy = true);
    try {
      final neg = await repo.acceptInitialPrice(widget.load.requestId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text(
              'Offer sent! Customer confirmation will lock the booking.',
            ),
          ),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => NegotiationScreen(negotiationId: neg.id),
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

  Future<void> _changePriceDialog() async {
    final repo = RepositoryScope.of(context);
    final driverId = repo.currentUser!.userId;
    final priceCtrl = TextEditingController(
      text: (widget.load.offeredPricePaise ~/ 100).toString(),
    );
    final noteCtrl = TextEditingController();

    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Price (Counteroffer)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Your price in INR',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Short note (optional)',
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
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
    if (submit != true || !mounted) return;

    final paise = CurrencyFormatter.parseRupeesToPaise(priceCtrl.text);
    if (paise == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.destructiveRed,
          content: Text('Please enter a valid positive INR amount.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final neg = await repo.submitOfferOrCounter(
        requestId: widget.load.requestId,
        driverId: driverId,
        amountPaise: paise,
        note: noteCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => NegotiationScreen(negotiationId: neg.id),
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
    final load = widget.load;

    return Scaffold(
      appBar: AppBar(title: Text(load.routeLabel)),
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
                          '${load.goods.goodsType} • ${load.goods.formattedWeight}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatPaise(load.offeredPricePaise),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Approximate cities shown. Exact addresses & contact numbers unlock after customer confirmation.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const Divider(height: 22),
                  Text('Vehicle required: ${load.goods.vehicleTypeRequired}'),
                  Text('Quantity: ${load.goods.quantity}'),
                  Text('Dimensions: ${load.goods.dimensionsText}'),
                  Text('Pickup: ${DateFormatter.shortDateTime(load.pickupAt)}'),
                  Text('Deadline: ${DateFormatter.shortDateTime(load.deliveryDeadline)}'),
                  Text(
                    'Loading / Unloading help: ${load.goods.loadingUnloadingNeeded ? 'Needed' : 'Not needed'}',
                  ),
                  if (load.goods.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Notes: ${load.goods.description}'),
                  ],
                  if (load.goods.handlingInstructions.isNotEmpty)
                    Text('Handling: ${load.goods.handlingInstructions}'),
                  if (load.goods.photoLabels.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: load.goods.photoLabels
                          .map((p) => Chip(
                                avatar: const Icon(Icons.image_outlined, size: 16),
                                label: Text(p),
                              ))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: AppColors.surfaceWhite,
            border: Border(top: BorderSide(color: AppColors.borderSubtle)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : _changePriceDialog,
                  child: Text(l10n.changePrice),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.successGreen,
                  ),
                  onPressed: _busy ? null : _acceptOfferedPrice,
                  child: Text(l10n.acceptPrice),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
