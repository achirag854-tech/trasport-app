import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/requests/create_request_screen.dart';
import 'package:chiragtimepass/features/requests/request_detail_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';

class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key, required this.customerId});

  final String customerId;

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final all = repo.getCustomerRequests(widget.customerId);

    final filtered = all.where((r) {
      if (_filter == 'open') {
        final hasOffers = repo
            .getNegotiationsForRequest(r.id)
            .any((n) => n.isOpenForNegotiation);
        return r.status == RequestStatus.open && !hasOffers;
      }
      if (_filter == 'negotiating') {
        final hasOffers = repo
            .getNegotiationsForRequest(r.id)
            .any((n) => n.isOpenForNegotiation);
        return r.status == RequestStatus.open && hasOffers;
      }
      if (_filter == 'booked') {
        return r.status.isActiveTrip || r.status == RequestStatus.delivered;
      }
      if (_filter == 'completed') {
        return r.status == RequestStatus.completed;
      }
      if (_filter == 'cancelled') {
        return r.status == RequestStatus.cancelled;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myRequests),
        actions: [
          IconButton(
            tooltip: l10n.sendGoodsTitle,
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CreateRequestScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                for (final item in [
                  ('all', 'All'),
                  ('open', l10n.open),
                  ('negotiating', l10n.negotiating),
                  ('booked', l10n.booked),
                  ('completed', l10n.completed),
                  ('cancelled', l10n.cancelled),
                ]) ...[
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _filter == item.$1,
                    onSelected: (_) => setState(() => _filter = item.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: AsyncStateView(
              isLoading: false,
              isEmpty: filtered.isEmpty,
              emptyTitle: l10n.noDataFound,
              emptySubtitle: 'Tap + to create a new goods transport request.',
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final req = filtered[index];
                  final offers = repo
                      .getNegotiationsForRequest(req.id)
                      .where((n) => n.isOpenForNegotiation)
                      .length;
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                RequestDetailScreen(requestId: req.id),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    req.routeLabel,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.formatPaise(
                                      req.offeredPricePaise),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${req.goods.goodsType} • ${req.goods.formattedWeight} • ${req.goods.vehicleTypeRequired}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _requestStatusPill(req.status),
                                if (req.status == RequestStatus.open)
                                  Text(
                                    '$offers driver offer${offers == 1 ? '' : 's'}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.successGreen,
                                    ),
                                  )
                                else
                                  Text(
                                    DateFormatter.shortDate(req.pickupAt),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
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

  Widget _requestStatusPill(RequestStatus status) {
    return switch (status) {
      RequestStatus.open => StatusPill.primary('OPEN'),
      RequestStatus.completed => StatusPill.success('COMPLETED'),
      RequestStatus.cancelled => StatusPill.danger('CANCELLED'),
      _ => StatusPill.warning(status.code.replaceAll('_', ' ')),
    };
  }
}
