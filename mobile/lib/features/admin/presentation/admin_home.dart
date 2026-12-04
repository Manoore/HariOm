import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/app_user.dart';
import '../../common/presentation/role_shell.dart';
import '../data/admin_repository.dart';
import 'admin_tools.dart';

final adminStatsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(adminRepositoryProvider).stats(),
);
final pendingApprovalsProvider =
    FutureProvider.autoDispose<List<PendingProvider>>(
  (ref) => ref.watch(adminRepositoryProvider).pendingApprovals(),
);
final adminUsersProvider = FutureProvider.autoDispose<List<AdminUser>>(
  (ref) => ref.watch(adminRepositoryProvider).users(limit: 100),
);

/// Admin / super-admin console (`pages/dashboards/AdminDashboard.js`).
/// Mobile covers the day-to-day work: stats, provider approvals, users and
/// announcements. Configuration tabs (system settings, payouts, libraries)
/// stay on the web — see README.
class AdminHome extends StatelessWidget {
  const AdminHome({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      title: 'Admin',
      showChat: false,
      tabs: [
        ShellTab(
          label: context.tr('dashboard.overview', 'Overview'),
          icon: Icons.insights_outlined,
          selectedIcon: Icons.insights,
          builder: (_) => const _StatsTab(),
        ),
        ShellTab(
          label: 'Approvals',
          icon: Icons.verified_user_outlined,
          selectedIcon: Icons.verified_user,
          builder: (_) => const ApprovalsTab(),
        ),
        ShellTab(
          label: 'Users',
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
          builder: (_) => const _UsersTab(),
        ),
        ShellTab(
          label: 'Tools',
          icon: Icons.handyman_outlined,
          selectedIcon: Icons.handyman_rounded,
          builder: (_) => const AdminToolsTab(),
        ),
      ],
    );
  }
}

class _StatsTab extends ConsumerWidget {
  const _StatsTab();

  Future<void> _announce(BuildContext context, WidgetRef ref) async {
    final title = await promptText(context, title: 'Announcement title');
    if (title == null || title.isEmpty || !context.mounted) return;
    final message = await promptText(context, title: 'Message');
    if (message == null || message.isEmpty || !context.mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Send to all users?',
      message: '"$title"\n\n$message',
      confirmLabel: 'Send',
    );
    if (!ok || !context.mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(adminRepositoryProvider).announce(title, message),
      success: 'Announcement sent',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(adminStatsProvider);
    final isAdmin =
        ref.watch(authControllerProvider).value?.role == UserRole.admin;
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(adminStatsProvider),
      data: (s) => RefreshableList(
        onRefresh: () => ref.refresh(adminStatsProvider.future),
        children: [
          const SizedBox(height: 12),
          StatGrid(
            children: [
              StatTile(
                label: 'Users',
                value: '${integer(s['total_users'])}',
                icon: Icons.people,
              ),
              StatTile(
                label: 'Pending approvals',
                value: '${integer(s['pending_verifications'])}',
                icon: Icons.pending_actions,
                color: AppColors.danger,
              ),
              StatTile(
                label: 'Priests',
                value: '${integer(s['total_priests'])}',
                icon: Icons.temple_hindu,
              ),
              StatTile(
                label: 'Astrologers',
                value: '${integer(s['total_astrologers'])}',
                icon: Icons.auto_awesome,
                color: AppColors.cosmicAccent,
              ),
              StatTile(
                label: 'Bookings',
                value: '${integer(s['total_bookings'])}',
                icon: Icons.event_note,
                color: AppColors.success,
              ),
              StatTile(
                label: 'Orders',
                value: '${integer(s['total_orders'])}',
                icon: Icons.receipt_long,
                color: AppColors.maroon,
              ),
            ],
          ),
          // The announce endpoint only accepts role "admin" (not
          // super_admin) — see README "Backend changes needed".
          if (isAdmin)
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.campaign_outlined),
                label: const Text('Send announcement'),
                onPressed: () => _announce(context, ref),
              ),
            ),
        ],
      ),
    );
  }
}

class ApprovalsTab extends ConsumerWidget {
  const ApprovalsTab({super.key});

  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    PendingProvider p,
  ) async {
    final ok = await runWithFeedback(
      context,
      () => ref.read(adminRepositoryProvider).approve(p.type, p.id),
      success: '${p.name} approved',
    );
    if (ok) {
      ref
        ..invalidate(pendingApprovalsProvider)
        ..invalidate(adminStatsProvider);
    }
  }

  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    PendingProvider p,
  ) async {
    final reason = await promptText(
      context,
      title: 'Reason for rejecting ${p.name}',
      hint: 'Shown to the provider',
    );
    if (reason == null || !context.mounted) return;
    final ok = await runWithFeedback(
      context,
      () => ref.read(adminRepositoryProvider).reject(
            p.type,
            p.id,
            reason.isEmpty
                ? 'Your profile does not meet our requirements'
                : reason,
          ),
      success: '${p.name} rejected',
    );
    if (ok) ref.invalidate(pendingApprovalsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(pendingApprovalsProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(pendingApprovalsProvider),
      data: (list) => list.isEmpty
          ? const EmptyState(
              icon: Icons.verified_user_outlined,
              message: 'No providers waiting for approval.',
            )
          : RefreshableList(
              onRefresh: () => ref.refresh(pendingApprovalsProvider.future),
              padding: const EdgeInsets.all(16),
              children: [
                for (final p in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      key: Key('pending_${p.type}_${p.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    p.name,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                                Chip(label: Text(titleCase(p.type))),
                              ],
                            ),
                            if (p.detail.isNotEmpty) Text(p.detail),
                            Text(
                              [p.email, p.phone]
                                  .where((s) => s.isNotEmpty)
                                  .join(' · '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton(
                                  onPressed: () => _reject(context, ref, p),
                                  child: const Text('Reject'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () => _approve(context, ref, p),
                                  child: const Text('Approve'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _UsersTab extends ConsumerWidget {
  const _UsersTab();

  static const _roles = [
    'devotee',
    'priest',
    'astrologer',
    'shop_owner',
    'admin',
  ];

  Future<void> _manage(
    BuildContext context,
    WidgetRef ref,
    AdminUser u,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(title: Text(u.name), subtitle: Text(u.email)),
          ListTile(
            leading: Icon(u.isActive ? Icons.block : Icons.check_circle),
            title: Text(u.isActive ? 'Deactivate account' : 'Activate account'),
            onTap: () => Navigator.pop(ctx, 'toggle'),
          ),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Change role'),
            onTap: () => Navigator.pop(ctx, 'role'),
          ),
        ],
      ),
    );
    if (action == null || !context.mounted) return;
    final repo = ref.read(adminRepositoryProvider);
    bool ok = false;
    if (action == 'toggle') {
      final confirmed = await confirmDialog(
        context,
        title: u.isActive ? 'Deactivate ${u.name}?' : 'Activate ${u.name}?',
        message: u.isActive ? 'They will not be able to sign in.' : null,
      );
      if (!confirmed || !context.mounted) return;
      ok = await runWithFeedback(
        context,
        () => repo.setUserActive(u.id, !u.isActive),
      );
    } else {
      final role = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Role'),
          children: [
            for (final r in _roles)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, r),
                child: Text(titleCase(r)),
              ),
          ],
        ),
      );
      if (role == null || role == u.role || !context.mounted) return;
      ok = await runWithFeedback(context, () => repo.setUserRole(u.id, role));
    }
    if (ok) ref.invalidate(adminUsersProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(adminUsersProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(adminUsersProvider),
      data: (list) => RefreshableList(
        onRefresh: () => ref.refresh(adminUsersProvider.future),
        children: [
          for (final u in list)
            ListTile(
              leading: Avatar(name: u.name),
              title: Text(u.name),
              subtitle: Text('${u.email}\n${titleCase(u.role)}'),
              isThreeLine: true,
              trailing: u.isActive
                  ? null
                  : const StatusChip('inactive'),
              onTap: () => _manage(context, ref, u),
            ),
        ],
      ),
    );
  }
}
