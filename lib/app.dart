import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/features/admin/admin_shell.dart';
import 'package:chiragtimepass/features/auth/auth_screen.dart';
import 'package:chiragtimepass/features/customer/customer_shell.dart';
import 'package:chiragtimepass/features/driver/driver_shell.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class TransportMarketplaceApp extends StatelessWidget {
  const TransportMarketplaceApp({
    super.key,
    required this.repository,
  });

  final MarketplaceRepository repository;

  @override
  Widget build(BuildContext context) {
    return RepositoryScope(
      repository: repository,
      child: AnimatedBuilder(
        animation: repository,
        builder: (context, _) {
          return MaterialApp(
            title: 'Transport Marketplace',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            locale: Locale(repository.localeCode),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: _RoleRouter(user: repository.currentUser),
          );
        },
      ),
    );
  }
}

class _RoleRouter extends StatelessWidget {
  const _RoleRouter({required this.user});

  final UserProfile? user;

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return const AuthScreen();
    }
    if (user!.status == AccountStatus.suspended) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.block_rounded,
                  size: 56,
                  color: AppColors.destructiveRed,
                ),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(context).suspendedAccount,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  user!.suspensionReason ?? 'Contact admin support.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => RepositoryScope.of(context).signOut(),
                  child: Text(AppLocalizations.of(context).signOut),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return switch (user!.role) {
      UserRole.customer => const CustomerShell(),
      UserRole.driver => const DriverShell(),
      UserRole.admin => const AdminShell(),
    };
  }
}
