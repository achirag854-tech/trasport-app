import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final items = repo.getNotificationsForCurrentUser();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notifications),
        actions: [
          if (items.any((n) => !n.isRead))
            TextButton(
              onPressed: () => repo.markAllNotificationsRead(),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: AsyncStateView(
        isLoading: false,
        isEmpty: items.isEmpty,
        emptyTitle: 'No notifications yet',
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final n = items[index];
            return Card(
              color: n.isRead ? AppColors.surfaceWhite : AppColors.primaryBlueSoft,
              child: ListTile(
                leading: Icon(
                  n.isRead
                      ? Icons.notifications_none
                      : Icons.notifications_active_rounded,
                  color: AppColors.primaryBlue,
                ),
                title: Text(
                  n.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(n.body),
                trailing: Text(
                  DateFormatter.timeOnly(n.createdAt),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
