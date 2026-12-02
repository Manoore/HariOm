import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../data/common_repository.dart';

final notificationsProvider =
    FutureProvider.autoDispose<List<AppNotification>>(
  (ref) => ref.watch(commonRepositoryProvider).notifications(),
);

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(notificationsProvider);
    final repo = ref.read(commonRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('notifications.title', 'Notifications')),
        actions: [
          TextButton(
            onPressed: () async {
              final ok = await runWithFeedback(context, repo.markAllRead);
              if (ok) ref.invalidate(notificationsProvider);
            },
            child: Text(
              context.tr('notifications.markAllRead', 'Mark all read'),
            ),
          ),
        ],
      ),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(notificationsProvider),
        data: (items) => items.isEmpty
            ? EmptyState(
                icon: Icons.notifications_none,
                message: context.tr(
                  'notifications.empty',
                  'No notifications yet',
                ),
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(notificationsProvider.future),
                children: [
                  for (final n in items)
                    ListTile(
                      leading: Icon(
                        n.isRead
                            ? Icons.notifications_none
                            : Icons.notifications_active,
                        color: n.isRead
                            ? AppColors.textSecondary
                            : AppColors.saffron,
                      ),
                      title: Text(
                        n.title,
                        style: TextStyle(
                          fontWeight:
                              n.isRead ? FontWeight.w400 : FontWeight.w700,
                        ),
                      ),
                      subtitle: Text('${n.message}\n${dateTime(n.createdAt)}'),
                      isThreeLine: true,
                      onTap: n.isRead
                          ? null
                          : () async {
                              await repo.markRead(n.id);
                              ref.invalidate(notificationsProvider);
                            },
                    ),
                ],
              ),
      ),
    );
  }
}
