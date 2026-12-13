import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/chat/chat_list_screen.dart';
import 'package:chiragtimepass/features/notifications/notifications_screen.dart';
import 'package:chiragtimepass/features/payments/payments_screen.dart';
import 'package:chiragtimepass/features/profile/profile_screen.dart';
import 'package:chiragtimepass/features/requests/create_request_screen.dart';
import 'package:chiragtimepass/features/requests/my_requests_screen.dart';
import 'package:chiragtimepass/features/requests/request_detail_screen.dart';
import 'package:chiragtimepass/features/tracking/tracking_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';

/// Customer dashboard & 4-tab shell matching Specification Section 3:
/// Home | Requests | Chat | Profile
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _tabIndex = 0;

  void _switchTab(int index) => setState(() => _tabIndex = index);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;

    final pages = [
      _CustomerHomeTab(
        onOpenRequests: () => _switchTab(1),
        onOpenProfile: () => _switchTab(3),
      ),
      MyRequestsScreen(customerId: user.userId),
      const ChatListScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      appBar: _tabIndex == 0
          ? AppBar(
              title: Text(l10n.appTitle),
              actions: [
                NotificationIconButton(
                  unreadCount: repo.unreadNotificationCount,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: l10n.profile,
                  icon: const Icon(Icons.account_circle_outlined),
                  onPressed: () => _switchTab(3),
                ),
              ],
            )
          : null,
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: _switchTab,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: l10n.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.list_alt_outlined),
            selectedIcon: const Icon(Icons.list_alt_rounded),
            label: l10n.requests,
          ),
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline),
            selectedIcon: const Icon(Icons.chat_bubble_rounded),
            label: l10n.chat,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person_rounded),
            label: l10n.profile,
          ),
        ],
      ),
    );
  }
}

class _CustomerHomeTab extends StatelessWidget {
  const _CustomerHomeTab({
    required this.onOpenRequests,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenRequests;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;
    final requests = repo.getCustomerRequests(user.userId);
    final bookings = repo.getBookingsForCurrentUser();

    int totalOffersCount = 0;
    for (final req in requests.where((r) => r.status == RequestStatus.open)) {
      totalOffersCount += repo
          .getNegotiationsForRequest(req.id)
          .where((n) => n.isOpenForNegotiation)
          .length;
    }

    TransportRequest? activeDelivery;
    Booking? activeBooking;
    for (final b in bookings) {
      final trip = repo.getTripForBooking(b.id);
      if (trip != null && trip.status.isActiveTrip) {
        activeBooking = b;
        activeDelivery = repo.getRequestAuthorized(b.requestId);
        break;
      }
    }

    final openWithOffers = requests.where((r) {
      if (r.status != RequestStatus.open) return false;
      return repo
          .getNegotiationsForRequest(r.id)
          .any((n) => n.isOpenForNegotiation);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Namaste, ${user.fullName}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${user.city} • ${l10n.customerRole}',
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 60,
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CreateRequestScreen()),
              );
            },
            icon: const Icon(Icons.add_box_rounded, size: 24),
            label: Text(l10n.sendGoods),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DashboardQuickTile(
                label: l10n.myRequests,
                badgeText: '${requests.length} total',
                icon: Icons.inventory_2_outlined,
                onTap: onOpenRequests,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DashboardQuickTile(
                label: l10n.driverOffers,
                badgeText: '$totalOffersCount active',
                icon: Icons.handshake_outlined,
                iconColor: AppColors.successGreen,
                onTap: () {
                  if (openWithOffers.isNotEmpty) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RequestDetailScreen(
                          requestId: openWithOffers.first.id,
                        ),
                      ),
                    );
                  } else {
                    onOpenRequests();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DashboardQuickTile(
                label: l10n.trackGoods,
                badgeText: activeDelivery != null ? l10n.inTransit : 'View trips',
                icon: Icons.location_on_outlined,
                onTap: () {
                  if (activeBooking != null) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TrackingScreen(bookingId: activeBooking!.id),
                      ),
                    );
                  } else {
                    onOpenRequests();
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DashboardQuickTile(
                label: l10n.payments,
                badgeText: '${repo.getPaymentsForCurrentUser().length} receipts',
                icon: Icons.payments_outlined,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PaymentsScreen()),
                  );
                },
              ),
            ),
          ],
        ),
        if (activeDelivery != null && activeBooking != null) ...[
          const SizedBox(height: 18),
          Card(
            color: AppColors.primaryBlueSoft,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const CircleAvatar(
                backgroundColor: AppColors.primaryBlue,
                child: Icon(Icons.local_shipping_rounded, color: Colors.white),
              ),
              title: Text(
                '${l10n.activeDelivery}: ${activeDelivery.routeLabel}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              subtitle: Text(
                '${activeDelivery.goods.goodsType} • ${CurrencyFormatter.formatPaise(activeBooking.agreedAmountPaise)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.arrow_forward_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TrackingScreen(bookingId: activeBooking!.id),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recent Requests',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            TextButton(
              onPressed: onOpenRequests,
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (requests.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No goods requests yet. Tap "${l10n.sendGoods}" to publish your first load.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          for (final req in requests.take(3)) ...[
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                title: Text(
                  req.routeLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${req.goods.goodsType} • ${req.goods.formattedWeight} • ${DateFormatter.shortDate(req.pickupAt)}',
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      CurrencyFormatter.formatPaise(req.offeredPricePaise),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      req.status.code.replaceAll('_', ' '),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RequestDetailScreen(requestId: req.id),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}
