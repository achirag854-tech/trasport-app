import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/chat/chat_list_screen.dart';
import 'package:chiragtimepass/features/driver/driver_subscreens.dart';
import 'package:chiragtimepass/features/driver/loads_screen.dart';
import 'package:chiragtimepass/features/notifications/notifications_screen.dart';
import 'package:chiragtimepass/features/profile/profile_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';

/// Driver dashboard & 4-tab shell matching Specification Section 4:
/// Home | Loads | Chat | Profile
class DriverShell extends StatefulWidget {
  const DriverShell({super.key});

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _tabIndex = 0;

  void _switchTab(int index) => setState(() => _tabIndex = index);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);

    final pages = [
      _DriverHomeTab(
        onOpenLoads: () => _switchTab(1),
        onOpenProfile: () => _switchTab(3),
      ),
      const LoadsScreen(),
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
            icon: const Icon(Icons.local_shipping_outlined),
            selectedIcon: const Icon(Icons.local_shipping_rounded),
            label: l10n.loads,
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

class _DriverHomeTab extends StatelessWidget {
  const _DriverHomeTab({
    required this.onOpenLoads,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenLoads;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;
    final driver = repo.getDriverProfile(user.userId);
    final vehicle = repo.getPrimaryVehicleForDriver(user.userId);
    final openLoads = repo.getOpenLoadsForDriver();
    final myOffers = repo.getNegotiationsForDriver(user.userId);
    final myTrips = repo.getBookingsForCurrentUser();

    final isVerified = driver?.isVerified ?? false;
    final isOnline = driver?.isOnline ?? false;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!isVerified)
          Card(
            color: AppColors.warningAmberSoft,
            child: ListTile(
              leading: const Icon(Icons.verified_user_outlined,
                  color: AppColors.warningAmber),
              title: Text(
                l10n.verificationPending,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Upload Licence, RC, Insurance & Permit in My Truck to unlock open loads.',
              ),
              trailing: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MyTruckScreen()),
                  );
                },
                child: Text(l10n.myTruck),
              ),
            ),
          ),
        if (!isVerified) const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            value: isOnline,
            onChanged: isVerified ? (v) => repo.toggleDriverOnline(v) : null,
            activeThumbColor: AppColors.successGreen,
            title: Text(
              isOnline ? l10n.online : l10n.offline,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isOnline ? AppColors.successGreen : AppColors.textSecondary,
              ),
            ),
            subtitle: Text(
              isOnline ? l10n.availableForLoads : l10n.notTakingLoads,
            ),
            secondary: Icon(
              Icons.circle,
              size: 16,
              color: isOnline ? AppColors.successGreen : AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 60,
          child: ElevatedButton.icon(
            onPressed: onOpenLoads,
            icon: const Icon(Icons.search_rounded, size: 24),
            label: Text(l10n.findLoads),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DashboardQuickTile(
                label: l10n.myTrips,
                badgeText: '${myTrips.length} trips',
                icon: Icons.route_outlined,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MyTripsScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DashboardQuickTile(
                label: l10n.myOffers,
                badgeText: '${myOffers.length} offers',
                icon: Icons.local_offer_outlined,
                iconColor: AppColors.successGreen,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MyOffersScreen()),
                  );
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
                label: l10n.earnings,
                badgeText: '${repo.getPaymentsForCurrentUser().length} payouts',
                icon: Icons.account_balance_wallet_outlined,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const DriverEarningsScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DashboardQuickTile(
                label: l10n.myTruck,
                badgeText: vehicle?.registrationNumber ?? 'Add truck',
                icon: Icons.fire_truck_outlined,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MyTruckScreen()),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (openLoads.isNotEmpty) ...[
          const Text(
            'Featured Load',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${openLoads.first.routeLabel} | ${openLoads.first.goods.formattedWeight} | ${CurrencyFormatter.formatPaise(openLoads.first.offeredPricePaise)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${openLoads.first.goods.goodsType} • ${openLoads.first.goods.vehicleTypeRequired} • Pickup ${DateFormatter.shortDate(openLoads.first.pickupAt)}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                LoadDetailScreen(load: openLoads.first),
                          ),
                        );
                      },
                      child: Text(l10n.viewLoad),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
