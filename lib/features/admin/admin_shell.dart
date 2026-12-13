import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/features/profile/profile_screen.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = [
      const _AdminOverviewTab(),
      const _AdminVerificationTab(),
      const _AdminTripsTab(),
      const _AdminMoreTab(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard_rounded),
            label: l10n.overview,
          ),
          NavigationDestination(
            icon: const Icon(Icons.verified_user_outlined),
            selectedIcon: const Icon(Icons.verified_user_rounded),
            label: l10n.verify,
          ),
          NavigationDestination(
            icon: const Icon(Icons.local_shipping_outlined),
            selectedIcon: const Icon(Icons.local_shipping_rounded),
            label: l10n.trips,
          ),
          NavigationDestination(
            icon: const Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: const Icon(Icons.admin_panel_settings_rounded),
            label: l10n.more,
          ),
        ],
      ),
    );
  }
}

class _AdminOverviewTab extends StatelessWidget {
  const _AdminOverviewTab();

  @override
  Widget build(BuildContext context) {
    final repo = RepositoryScope.of(context);
    final users = repo.getAllUsersForAdmin();
    final drivers = repo.getAllDriversForAdmin();
    final requests = repo.getAllRequestsForAdmin();
    final bookings = repo.getAllBookingsForAdmin();
    final payments = repo.getAllPaymentsForAdmin();
    final complaints = repo.getComplaintsForAdmin();

    final verifiedDrivers = drivers.where((d) => d.isVerified).length;
    final openRequests =
        requests.where((r) => r.status == RequestStatus.open).length;
    final activeTrips = requests.where((r) => r.status.isActiveTrip).length;
    final completedTrips =
        requests.where((r) => r.status == RequestStatus.completed).length;
    final openDisputes =
        complaints.where((c) => c.status == ComplaintStatus.open).length;
    final platformRevenue =
        payments.fold<int>(0, (s, p) => s + p.platformFeePaise);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Overview'),
        actions: [
          IconButton(
            tooltip: 'Profile & Settings',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _KpiCard(
                label: 'Users / Verified Drivers',
                value: '${users.length} / $verifiedDrivers',
                color: AppColors.primaryBlue,
              ),
              _KpiCard(
                label: 'Open Requests',
                value: '$openRequests',
                color: AppColors.primaryBlueDark,
              ),
              _KpiCard(
                label: 'Active / Completed Trips',
                value: '$activeTrips / $completedTrips',
                color: AppColors.successGreen,
              ),
              _KpiCard(
                label: 'Open Disputes',
                value: '$openDisputes',
                color: openDisputes > 0
                    ? AppColors.destructiveRed
                    : AppColors.textSecondary,
              ),
              _KpiCard(
                label: 'Platform Revenue (5%)',
                value: CurrencyFormatter.formatPaise(platformRevenue),
                color: AppColors.successGreen,
              ),
              _KpiCard(
                label: 'Total Bookings',
                value: '${bookings.length}',
                color: AppColors.primaryBlue,
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Recent Audit Trail',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final log in repo.getAuditLogsForAdmin().take(5)) ...[
            Card(
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.history, color: AppColors.primaryBlue),
                title: Text(
                  log.action,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(log.summary),
                trailing: Text(
                  DateFormatter.timeOnly(log.createdAt),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminVerificationTab extends StatelessWidget {
  const _AdminVerificationTab();

  @override
  Widget build(BuildContext context) {
    final repo = RepositoryScope.of(context);
    final drivers = repo.getAllDriversForAdmin();
    final docs = repo.getVerificationQueueForAdmin();

    return Scaffold(
      appBar: AppBar(title: const Text('Verification Queue')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Driver Accounts',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final d in drivers) ...[
            Builder(
              builder: (context) {
                final profile = repo.getProfile(d.userId);
                final vehicle = repo.getPrimaryVehicleForDriver(d.userId);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                profile?.fullName ?? d.userId,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (d.isVerified)
                              StatusPill.success('VERIFIED')
                            else if (d.verificationStatus ==
                                VerificationStatus.rejected)
                              StatusPill.danger('REJECTED')
                            else
                              StatusPill.warning('PENDING'),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'DL: ${d.licenceNumber} • Truck: ${vehicle?.registrationNumber ?? 'None'} (${vehicle?.vehicleType ?? '-'})',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (!d.isVerified) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.destructiveRed,
                                    side: const BorderSide(
                                        color: AppColors.destructiveRed),
                                  ),
                                  onPressed: () => repo.adminReviewDriverVerification(
                                    driverId: d.userId,
                                    approve: false,
                                    reason: 'Unclear RC or licence copy',
                                  ),
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.successGreen,
                                  ),
                                  onPressed: () => repo.adminReviewDriverVerification(
                                    driverId: d.userId,
                                    approve: true,
                                  ),
                                  child: const Text('Approve Driver'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 12),
          const Text(
            'Submitted Documents',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final doc in docs) ...[
            Card(
              child: ListTile(
                title: Text(
                  '${doc.ownerName} • ${doc.docType.name.toUpperCase()}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(doc.fileName),
                trailing: doc.status == DocumentStatus.pending
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Reject document',
                            icon: const Icon(Icons.close,
                                color: AppColors.destructiveRed),
                            onPressed: () => repo.adminReviewDocument(
                              documentId: doc.id,
                              approve: false,
                              reason: 'Illegible scan',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Approve document',
                            icon: const Icon(Icons.check,
                                color: AppColors.successGreen),
                            onPressed: () => repo.adminReviewDocument(
                              documentId: doc.id,
                              approve: true,
                            ),
                          ),
                        ],
                      )
                    : StatusPill.success(doc.status.name.toUpperCase()),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _AdminTripsTab extends StatefulWidget {
  const _AdminTripsTab();

  @override
  State<_AdminTripsTab> createState() => _AdminTripsTabState();
}

class _AdminTripsTabState extends State<_AdminTripsTab> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepositoryScope.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();
    final requests = repo.getAllRequestsForAdmin().where((r) {
      if (query.isEmpty) return true;
      return r.routeLabel.toLowerCase().contains(query) ||
          r.status.code.toLowerCase().contains(query) ||
          r.goods.goodsType.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Requests & Trips Monitor')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search city, goods, or status...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final r = requests[index];
                final customer = repo.getProfile(r.customerId);
                return Card(
                  child: ListTile(
                    title: Text(
                      r.routeLabel,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${customer?.fullName ?? r.customerId} • ${r.goods.goodsType} (${r.goods.formattedWeight})',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          CurrencyFormatter.formatPaise(r.offeredPricePaise),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                        Text(
                          r.status.code,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminMoreTab extends StatefulWidget {
  const _AdminMoreTab();

  @override
  State<_AdminMoreTab> createState() => _AdminMoreTabState();
}

class _AdminMoreTabState extends State<_AdminMoreTab> {
  String _section = 'users';

  Future<void> _suspendUserDialog(UserProfile u) async {
    final repo = RepositoryScope.of(context);
    final isSuspended = u.status == AccountStatus.suspended;
    final ctrl = TextEditingController(
      text: isSuspended ? 'Review cleared' : 'Fraudulent or policy violation',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isSuspended ? 'Reactivate User' : 'Suspend User'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Audit reason *'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  isSuspended ? AppColors.successGreen : AppColors.destructiveRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isSuspended ? 'Reactivate' : 'Suspend'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await repo.adminSetUserSuspension(
        userId: u.userId,
        suspend: !isSuspended,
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
    final repo = RepositoryScope.of(context);
    final users = repo.getAllUsersForAdmin();
    final payments = repo.getAllPaymentsForAdmin();
    final complaints = repo.getComplaintsForAdmin();
    final logs = repo.getAuditLogsForAdmin();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Operations'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'users', label: Text('Users')),
                ButtonSegment(value: 'finance', label: Text('Finance')),
                ButtonSegment(value: 'support', label: Text('Support')),
                ButtonSegment(value: 'audit', label: Text('Audit')),
              ],
              selected: {_section},
              onSelectionChanged: (s) => setState(() => _section = s.first),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: switch (_section) {
                'users' => users
                    .map(
                      (u) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              '${u.fullName} (${u.role.name.toUpperCase()})',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text('${u.city} • ${u.phone}'),
                            trailing: u.role == UserRole.admin
                                ? StatusPill.primary('ADMIN')
                                : TextButton(
                                    onPressed: () => _suspendUserDialog(u),
                                    child: Text(
                                      u.status == AccountStatus.suspended
                                          ? 'Reactivate'
                                          : 'Suspend',
                                      style: TextStyle(
                                        color: u.status == AccountStatus.suspended
                                            ? AppColors.successGreen
                                            : AppColors.destructiveRed,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
                'finance' => [
                    Card(
                      color: AppColors.primaryBlueSoft,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Commission & Reconciliation Summary',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Gross Fares: ${CurrencyFormatter.formatPaise(payments.fold<int>(0, (s, p) => s + p.agreedFarePaise))}',
                            ),
                            Text(
                              'Platform Revenue (5%): ${CurrencyFormatter.formatPaise(payments.fold<int>(0, (s, p) => s + p.platformFeePaise))}',
                            ),
                            Text(
                              'Driver Payouts: ${CurrencyFormatter.formatPaise(payments.fold<int>(0, (s, p) => s + p.driverPayoutPaise))}',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...payments.map(
                      (p) => Card(
                        child: ListTile(
                          title: Text(p.invoiceNumber),
                          subtitle: Text(
                            'Ref ${p.transactionReference} • Fee ${CurrencyFormatter.formatPaise(p.platformFeePaise)}',
                          ),
                          trailing: Text(
                            CurrencyFormatter.formatPaise(p.agreedFarePaise),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                  ],
                'support' => complaints
                    .map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              '${c.category} • ${c.reporterName}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(c.description),
                            trailing: c.status == ComplaintStatus.open
                                ? FilledButton(
                                    onPressed: () => repo.adminResolveComplaint(
                                      complaintId: c.id,
                                      status: ComplaintStatus.resolved,
                                      resolutionNotes: 'Resolved by admin support',
                                    ),
                                    child: const Text('Resolve'),
                                  )
                                : StatusPill.success(c.status.name.toUpperCase()),
                          ),
                        ),
                      ),
                    )
                    .toList(),
                _ => logs
                    .map(
                      (l) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Card(
                          child: ListTile(
                            dense: true,
                            title: Text(
                              l.action,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(l.summary),
                            trailing: Text(DateFormatter.shortDateTime(l.createdAt)),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              },
            ),
          ),
        ],
      ),
    );
  }
}
