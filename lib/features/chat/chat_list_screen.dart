import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/core/widgets/common_widgets.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);
    final user = repo.currentUser!;

    final bookings = repo.getBookingsForCurrentUser();
    final negotiations = user.role == UserRole.driver
        ? repo.getNegotiationsForDriver(user.userId)
        : repo
            .getCustomerRequests(user.userId)
            .expand((r) => repo.getNegotiationsForRequest(r.id))
            .toList();

    final items = <({String key, String title, String subtitle})>[];
    for (final b in bookings) {
      final req = repo.getRequestAuthorized(b.requestId);
      items.add((
        key: b.id,
        title: 'Trip • ${req?.routeLabel ?? b.id}',
        subtitle: 'Confirmed ${CurrencyFormatter.formatPaise(b.agreedAmountPaise)}',
      ));
    }
    for (final n in negotiations) {
      final driver = repo.getProfile(n.driverId)?.fullName ?? 'Driver';
      items.add((
        key: n.id,
        title: 'Offer Chat • $driver',
        subtitle:
            'Latest offer ${CurrencyFormatter.formatPaise(n.currentAmountPaise)} (${n.status.name})',
      ));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.chat)),
      body: AsyncStateView(
        isLoading: false,
        isEmpty: items.isEmpty,
        emptyTitle: 'No active chats yet',
        emptySubtitle: 'Chats open when offers or bookings are created.',
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = items[index];
            final msgs = repo.getMessages(item.key);
            final preview = msgs.isNotEmpty ? msgs.last.body : item.subtitle;
            return Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryBlueSoft,
                  child: Icon(Icons.chat_outlined, color: AppColors.primaryBlue),
                ),
                title: Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatThreadScreen(
                        threadKey: item.key,
                        title: item.title,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({
    super.key,
    required this.threadKey,
    required this.title,
  });

  final String threadKey;
  final String title;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final _msgCtrl = TextEditingController();

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    await RepositoryScope.of(context).sendChatMessage(
      threadKey: widget.threadKey,
      body: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepositoryScope.of(context);
    final me = repo.currentUser!;
    final messages = repo.getMessages(widget.threadKey);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.primaryBlueSoft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: const Text(
              'Text messages do not change agreed prices. Use Accept / Change Price on the offer screen for binding prices.',
              style: TextStyle(fontSize: 12, color: AppColors.primaryBlueDark),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final m = messages[index];
                final isMe = m.senderId == me.userId;
                return Align(
                  alignment:
                      isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxWidth: 300),
                    decoration: BoxDecoration(
                      color: isMe
                          ? AppColors.primaryBlue
                          : AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: isMe
                          ? null
                          : Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.senderName,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isMe ? Colors.white70 : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          m.body,
                          style: TextStyle(
                            color: isMe ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              color: AppColors.surfaceWhite,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Write a message...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
