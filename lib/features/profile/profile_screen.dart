import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmDelete(BuildContext context) async {
    final repo = RepositoryScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text(
          'Your profile will be deactivated and personal contact data marked for deletion. Active deliveries must finish first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.destructiveRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await repo.requestAccountDeletion();
    } on MarketplaceException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.destructiveRed,
            content: Text(e.message),
          ),
        );
      }
    }
  }

  Future<void> _openSupportDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Support & Help'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'How can our support team help?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await RepositoryScope.of(context).fileComplaint(
        category: 'General Support',
        description: ctrl.text,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('Support request sent.'),
          ),
        );
      }
    } on MarketplaceException catch (e) {
      if (context.mounted) {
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
    final user = repo.currentUser;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profile)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primaryBlueSoft,
                child: Icon(Icons.person, color: AppColors.primaryBlue, size: 28),
              ),
              title: Text(
                user.fullName,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${user.role.name.toUpperCase()} • ${user.city}\n${user.phone}',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.language,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final lang in [
                        ('en', l10n.english),
                        ('hi', l10n.hindi),
                        ('gu', l10n.gujarati),
                      ])
                        ChoiceChip(
                          label: Text(lang.$2),
                          selected: repo.localeCode == lang.$1,
                          onSelected: (_) => repo.setLocaleCode(lang.$1),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: Text(l10n.support),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openSupportDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Export My Data Summary'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Personal Data Export'),
                        content: Text(
                          'Name: ${user.fullName}\nPhone: ${user.phone}\nCity: ${user.city}\nRole: ${user.role.name}\nLanguage: ${user.preferredLanguage}',
                        ),
                        actions: [
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined,
                      color: AppColors.destructiveRed),
                  title: Text(
                    l10n.deleteAccount,
                    style: const TextStyle(color: AppColors.destructiveRed),
                  ),
                  onTap: () => _confirmDelete(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => repo.signOut(),
            icon: const Icon(Icons.logout),
            label: Text('${l10n.signOut} / Switch Role'),
          ),
          if (!repo.isLiveBackend) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () async {
                await repo.resetLocalSandbox();
              },
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset Demo Data to Defaults'),
            ),
          ],
        ],
      ),
    );
  }
}
