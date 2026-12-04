import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/app_user.dart';

/// Generic GET provider for admin screens, keyed by path.
final _getProvider = FutureProvider.autoDispose.family<Json, String>(
  (ref, path) async => asJson(await ref.watch(apiClientProvider).get(path)),
);

void _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// "Tools" tab: platform configuration and money operations.
class AdminToolsTab extends ConsumerWidget {
  const AdminToolsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSuper =
        ref.watch(authControllerProvider).value?.role == UserRole.superAdmin;
    final sections = [
      (
        'Money',
        [
          (
            Icons.insights_rounded,
            'Payments',
            AppColors.leaf,
            const _PaymentsScreen(),
          ),
          (
            Icons.payments_rounded,
            'Payouts',
            AppColors.indigo,
            const _PayoutsScreen(),
          ),
          (
            Icons.undo_rounded,
            'Refunds',
            AppColors.sindoor,
            const _RefundsScreen(),
          ),
        ],
      ),
      (
        'Catalogue',
        [
          (
            Icons.local_fire_department_rounded,
            'Puja types',
            AppColors.saffron,
            const _PujaTypesScreen(),
          ),
          (
            Icons.ondemand_video_rounded,
            'Video library',
            AppColors.lotus,
            const _VideoLibraryScreen(),
          ),
          (
            Icons.graphic_eq_rounded,
            'Audio library',
            AppColors.goldDark,
            const _AudioLibraryScreen(),
          ),
          (
            Icons.diversity_3_rounded,
            'Subcastes',
            AppColors.peacock,
            const _SubcastesScreen(),
          ),
        ],
      ),
      (
        'Platform',
        [
          (
            Icons.tune_rounded,
            'Settings',
            AppColors.maroon,
            const _PlatformSettingsScreen(),
          ),
          (
            Icons.settings_suggest_rounded,
            'System config',
            AppColors.textSecondary,
            const _SystemConfigScreen(),
          ),
          (
            Icons.feedback_rounded,
            'Feedback',
            AppColors.saffronDark,
            const _FeedbackScreen(),
          ),
          if (isSuper)
            (
              Icons.admin_panel_settings_rounded,
              'Admins',
              AppColors.indigo,
              const _AdminsScreen(),
            ),
        ],
      ),
    ];
    var n = 0;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final (title, items) in sections) ...[
          SectionHeader(title),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                for (final (icon, label, color, screen) in items)
                  SoftCard(
                    padding: const EdgeInsets.all(12),
                    shadowTint: color,
                    onTap: () => _push(context, screen),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconBubble(icon: icon, color: color, size: 44),
                        const SizedBox(height: 10),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ).enter(index: n++),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Scaffold + AsyncView over a GET path, with pull-to-refresh.
class _AdminPage extends ConsumerWidget {
  const _AdminPage({
    required this.title,
    required this.path,
    required this.builder,
    this.fab,
  });

  final String title;
  final String path;
  final List<Widget> Function(BuildContext, WidgetRef, Json) builder;
  final Widget Function(BuildContext, WidgetRef)? fab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_getProvider(path));
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: fab?.call(context, ref),
      body: AsyncView(
        value: data,
        onRetry: () => ref.invalidate(_getProvider(path)),
        data: (j) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(_getProvider(path)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: builder(context, ref, j),
          ),
        ),
      ),
    );
  }
}

Future<void> _run(
  BuildContext context,
  WidgetRef ref,
  String path,
  Future<void> Function(ApiClient api) action, {
  String? success,
}) async {
  final ok = await runWithFeedback(
    context,
    () => action(ref.read(apiClientProvider)),
    success: success,
  );
  if (ok) ref.invalidate(_getProvider(path));
}

/// Simple form dialog: returns field values, or null when cancelled.
Future<Map<String, String>?> _form(
  BuildContext context, {
  required String title,
  required List<(String key, String label, String initial)> fields,
  String action = 'Save',
}) {
  final ctrls = {
    for (final (k, _, v) in fields) k: TextEditingController(text: v),
  };
  return showDialog<Map<String, String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (k, label, _) in fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: ctrls[k],
                  obscureText: k == 'password',
                  decoration: InputDecoration(labelText: label),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, {
            for (final e in ctrls.entries) e.key: e.value.text.trim(),
          }),
          child: Text(action),
        ),
      ],
    ),
  );
}

Widget _emptyIf(bool empty, String message) => empty
    ? Padding(
        padding: const EdgeInsets.only(top: 60),
        child: EmptyState(message: message, icon: Icons.inbox_rounded),
      )
    : const SizedBox.shrink();

// -------------------------------------------------------------- payments

class _PaymentsScreen extends ConsumerWidget {
  const _PaymentsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txns = ref.watch(_getProvider('/api/admin/payments/transactions'));
    return _AdminPage(
      title: 'Payments',
      path: '/api/admin/payments/dashboard',
      builder: (context, ref, j) {
        final s = asJson(j['summary']);
        final byType = asJson(j['by_type']);
        final payouts = asJson(j['provider_payouts']);
        final list = asJsonList(txns.value?['transactions']);
        return [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.templeGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total revenue',
                  style: TextStyle(color: Colors.white70),
                ),
                Text(
                  rupees(dbl(s['total_revenue'])),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final (k, l) in const [
                      ('today_revenue', 'Today'),
                      ('week_revenue', 'This week'),
                      ('month_revenue', 'This month'),
                    ])
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rupees(dbl(s[k])),
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              l,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ).enter(),
          const SizedBox(height: 14),
          StatGrid(
            children: [
              StatTile(
                label: 'Platform fees',
                value: rupees(dbl(s['platform_fees_earned'])),
                icon: Icons.account_balance_rounded,
                color: AppColors.leaf,
              ),
              StatTile(
                label: 'GST collected',
                value: rupees(dbl(s['gst_collected'])),
                icon: Icons.receipt_rounded,
                color: AppColors.indigo,
              ),
              StatTile(
                label: 'Payouts due',
                value: rupees(dbl(payouts['total_due'])),
                icon: Icons.payments_rounded,
                color: AppColors.sindoor,
              ),
              StatTile(
                label: 'Fee / GST',
                value:
                    '${dbl(s['platform_fee_pct']).toStringAsFixed(1)}% / '
                    '${dbl(s['gst_pct']).toStringAsFixed(0)}%',
                icon: Icons.percent_rounded,
                color: AppColors.goldDark,
              ),
            ],
          ),
          const SectionHeader(
            'By source',
            padding: EdgeInsets.fromLTRB(4, 22, 4, 10),
          ),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final e in byType.entries)
                  ListTile(
                    title: Text(
                      titleCase(e.key.replaceAll('_', ' ')),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${integer(asJson(e.value)['count'])} payments',
                    ),
                    trailing: Text(
                      rupees(dbl(asJson(e.value)['total'])),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
          ),
          const SectionHeader(
            'Recent transactions',
            padding: EdgeInsets.fromLTRB(4, 22, 4, 10),
          ),
          _emptyIf(list.isEmpty, 'No transactions yet.'),
          for (final t in list.take(30))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            str(t['user_name'], str(t['user_email'], 'User')),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${titleCase(str(t['payment_type']))} · '
                            '${str(t['payment_method'])} · '
                            '${shortDate(date(t['created_at']))}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          rupees(dbl(t['amount'])),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        StatusChip(str(t['payment_status'], 'paid')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}

// --------------------------------------------------------------- payouts

class _PayoutsScreen extends StatelessWidget {
  const _PayoutsScreen();
  static const path = '/api/admin/payouts/pending';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Payouts',
      path: path,
      builder: (context, ref, j) {
        final list = asJsonList(j['providers']);
        return [
          SoftCard(
            gradient: AppColors.goldGradient,
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pending to providers',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.maroonDark,
                    ),
                  ),
                ),
                Text(
                  rupees(dbl(j['total_pending'])),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.maroonDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _emptyIf(list.isEmpty, 'Everyone has been paid. 🙏'),
          for (final p in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Avatar(name: str(p['name'], str(p['owner_name']))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                str(p['name'], str(p['owner_name'])),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${titleCase(str(p['provider_type']).replaceAll('_', ' '))}'
                                ' · ${integer(p['transaction_count'])} txns',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          rupees(dbl(p['pending_amount'])),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                            color: AppColors.saffronDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Gross ${rupees(dbl(p['gross_earnings']))} · fee '
                      '${rupees(dbl(p['platform_fee']))} · already paid '
                      '${rupees(dbl(p['already_paid']))}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('Record payout'),
                        onPressed: () async {
                          final f = await _form(
                            context,
                            title: 'Record a payout you’ve sent',
                            action: 'Record',
                            fields: [
                              (
                                'amount',
                                'Amount (₹)',
                                dbl(p['pending_amount']).toStringAsFixed(2),
                              ),
                              ('payment_mode', 'Mode (UPI, bank…)', 'UPI'),
                              ('reference', 'Reference / UTR', ''),
                              ('notes', 'Notes', ''),
                            ],
                          );
                          if (f == null || !context.mounted) return;
                          await _run(
                            context,
                            ref,
                            path,
                            (api) => api.post(
                              '/api/admin/payouts/record',
                              body: {
                                'provider_id': str(p['provider_id']),
                                'provider_type': str(p['provider_type']),
                                'amount': dbl(f['amount']),
                                'payment_mode': f['payment_mode'],
                                'reference': f['reference'],
                                'notes': f['notes'],
                              },
                            ),
                            success: 'Payout recorded',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}

// --------------------------------------------------------------- refunds

class _RefundsScreen extends StatelessWidget {
  const _RefundsScreen();
  static const path = '/api/admin/refunds/eligible';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Refunds',
      path: path,
      builder: (context, ref, j) {
        final list = asJsonList(j['eligible']);
        return [
          _emptyIf(list.isEmpty, 'No cancelled payments waiting for a refund.'),
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            str(
                              r['description'],
                              titleCase(str(r['source_type'])),
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          rupees(dbl(r['amount'] ?? r['price'])),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${str(r['user_name'])} · ${str(r['user_email'])}\n'
                      '${titleCase(str(r['source_type']))} · '
                      '${str(r['payment_method'])} · '
                      '${shortDate(date(r['created_at']))}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.sindoor,
                        ),
                        icon: const Icon(Icons.undo_rounded),
                        label: const Text('Refund'),
                        onPressed: () async {
                          final f = await _form(
                            context,
                            title: 'Refund ${str(r['user_name'])}',
                            action: 'Continue',
                            fields: [
                              (
                                'amount',
                                'Amount (₹)',
                                dbl(
                                  r['amount'] ?? r['price'],
                                ).toStringAsFixed(2),
                              ),
                              ('reason', 'Reason', 'Cancelled'),
                            ],
                          );
                          if (f == null || !context.mounted) return;
                          final amount = dbl(f['amount']);
                          if (!await confirmDialog(
                                context,
                                title: 'Refund ${rupees(amount)}?',
                                message:
                                    'Money goes back through '
                                    '${str(r['payment_method'], 'the original method')}. '
                                    'This can’t be undone.',
                                confirmLabel: 'Refund',
                              ) ||
                              !context.mounted) {
                            return;
                          }
                          await _run(
                            context,
                            ref,
                            path,
                            (api) => api.post(
                              '/api/admin/refunds/process',
                              body: {
                                'source_id': str(r['id']),
                                'source_type': str(r['source_type']),
                                'refund_amount': amount,
                                'reason': f['reason'],
                                'payment_method': str(r['payment_method']),
                                'payment_intent_id': str(
                                  r['payment_intent_id'],
                                ),
                              },
                            ),
                            success: 'Refund processed',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}

// ----------------------------------------------------------- puja types

class _PujaTypesScreen extends StatelessWidget {
  const _PujaTypesScreen();
  static const path = '/api/admin/puja-types';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Puja types',
      path: path,
      fab: (context, ref) => FloatingActionButton(
        backgroundColor: AppColors.saffron,
        foregroundColor: Colors.white,
        onPressed: () async {
          final f = await _form(
            context,
            title: 'New puja type',
            fields: [('name', 'Name', ''), ('category', 'Category', '')],
          );
          if (f == null || f['name']!.isEmpty || !context.mounted) return;
          await _run(
            context,
            ref,
            path,
            (api) => api.post(path, body: f),
            success: 'Added',
          );
        },
        child: const Icon(Icons.add_rounded),
      ),
      builder: (context, ref, j) {
        final list = asJsonList(j['puja_types']);
        final byCat = <String, List<Json>>{};
        for (final p in list) {
          byCat.putIfAbsent(str(p['category'], 'Other'), () => []).add(p);
        }
        return [
          _emptyIf(list.isEmpty, 'No puja types yet.'),
          for (final e in byCat.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Text(
                e.key,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final p in e.value)
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile(
                        title: Text(str(p['name'])),
                        value: boolean(p['is_active'], true),
                        onChanged: (v) => _run(
                          context,
                          ref,
                          path,
                          (api) => api.put(
                            '$path/${str(p['id'])}',
                            body: {'is_active': v},
                          ),
                        ),
                        secondary: IconButton(
                          icon: const Icon(Icons.edit_rounded, size: 20),
                          onPressed: () async {
                            final f = await _form(
                              context,
                              title: 'Edit puja type',
                              fields: [
                                ('name', 'Name', str(p['name'])),
                                ('category', 'Category', str(p['category'])),
                              ],
                            );
                            if (f == null || !context.mounted) return;
                            await _run(
                              context,
                              ref,
                              path,
                              (api) =>
                                  api.put('$path/${str(p['id'])}', body: f),
                              success: 'Saved',
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ];
      },
    );
  }
}

// --------------------------------------------------------- media library

String? _youtubeId(String input) {
  final s = input.trim();
  final m = RegExp(
    r'(?:v=|youtu\.be/|/live/|/shorts/|/embed/)([A-Za-z0-9_-]{11})',
  ).firstMatch(s);
  if (m != null) return m.group(1);
  return RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(s) ? s : null;
}

class _VideoLibraryScreen extends StatelessWidget {
  const _VideoLibraryScreen();
  static const path = '/api/admin/video-library';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Video library',
      path: path,
      fab: (context, ref) => FloatingActionButton(
        backgroundColor: AppColors.lotus,
        foregroundColor: Colors.white,
        onPressed: () async {
          final f = await _form(
            context,
            title: 'Add a YouTube video',
            fields: [
              ('url', 'YouTube link', ''),
              ('title', 'Title', ''),
              ('artist', 'Artist / channel', ''),
              ('category', 'Category (aarti, bhajans…)', 'bhajans'),
              ('duration', 'Duration (e.g. 5:30)', ''),
            ],
          );
          if (f == null || !context.mounted) return;
          final id = _youtubeId(f['url']!);
          if (id == null) {
            showSnack(
              context,
              'That doesn’t look like a YouTube link',
              error: true,
            );
            return;
          }
          await _run(
            context,
            ref,
            path,
            (api) => api.post(
              path,
              body: {
                'video_id': id,
                'title': f['title'],
                'artist': f['artist'],
                'category': f['category'],
                'duration': f['duration'],
              },
            ),
            success: 'Video added',
          );
        },
        child: const Icon(Icons.add_rounded),
      ),
      builder: (context, ref, j) {
        final list = asJsonList(j['videos']);
        return [
          _emptyIf(list.isEmpty, 'No videos yet.'),
          for (final v in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 110,
                        height: 62,
                        child: AppImage(url: strOrNull(v['thumbnail'])),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            str(v['title']),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${titleCase(str(v['category']).replaceAll('_', ' '))}'
                            ' · ${str(v['duration'])}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        if (!await confirmDialog(
                              context,
                              title: 'Remove “${str(v['title'])}”?',
                            ) ||
                            !context.mounted) {
                          return;
                        }
                        await _run(
                          context,
                          ref,
                          path,
                          (api) => api.delete('$path/${str(v['id'])}'),
                          success: 'Removed',
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}

class _AudioLibraryScreen extends StatelessWidget {
  const _AudioLibraryScreen();
  static const path = '/api/admin/audio-library';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Audio library',
      path: path,
      fab: (context, ref) => FloatingActionButton(
        backgroundColor: AppColors.goldDark,
        foregroundColor: Colors.white,
        onPressed: () async {
          final f = await _form(
            context,
            title: 'Add a chant',
            fields: [
              ('title', 'Title', ''),
              ('search_query', 'Archive.org search words', ''),
              ('category', 'Category', 'DAILY SHLOKAS'),
            ],
          );
          if (f == null || f['title']!.isEmpty || !context.mounted) return;
          await _run(
            context,
            ref,
            path,
            (api) => api.post(path, body: f),
            success: 'Chant added',
          );
        },
        child: const Icon(Icons.add_rounded),
      ),
      builder: (context, ref, j) {
        final list = asJsonList(j['items']);
        final byCat = <String, List<Json>>{};
        for (final a in list) {
          byCat.putIfAbsent(str(a['category'], 'Other'), () => []).add(a);
        }
        return [
          _emptyIf(list.isEmpty, 'No chants yet.'),
          for (final e in byCat.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Text(
                titleCase(e.key.toLowerCase()),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final a in e.value)
                    ListTile(
                      dense: true,
                      title: Text(
                        str(a['title']),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('Search: ${str(a['search_query'])}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          if (!await confirmDialog(
                                context,
                                title: 'Remove “${str(a['title'])}”?',
                              ) ||
                              !context.mounted) {
                            return;
                          }
                          await _run(
                            context,
                            ref,
                            path,
                            (api) => api.delete('$path/${str(a['id'])}'),
                            success: 'Removed',
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ];
      },
    );
  }
}

// ------------------------------------------------------------- subcastes

class _SubcastesScreen extends StatelessWidget {
  const _SubcastesScreen();
  static const path = '/api/subcastes';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Subcastes',
      path: path,
      fab: (context, ref) => FloatingActionButton(
        backgroundColor: AppColors.peacock,
        foregroundColor: Colors.white,
        onPressed: () async {
          final name = await promptText(context, title: 'Add subcaste');
          if (name == null || name.isEmpty || !context.mounted) return;
          await _run(
            context,
            ref,
            path,
            (api) => api.post(path, body: {'name': name}),
            success: 'Added',
          );
        },
        child: const Icon(Icons.add_rounded),
      ),
      builder: (context, ref, j) {
        final list = asJsonList(j['subcastes']);
        return [
          _emptyIf(
            list.isEmpty,
            'No subcastes yet. They appear as choices on profiles.',
          ),
          if (list.isNotEmpty)
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final s in list)
                    ListTile(
                      title: Text(str(s['name'])),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_rounded, size: 20),
                            onPressed: () async {
                              final n = await promptText(
                                context,
                                title: 'Rename',
                                initial: str(s['name']),
                              );
                              if (n == null || n.isEmpty || !context.mounted) {
                                return;
                              }
                              await _run(
                                context,
                                ref,
                                path,
                                (api) => api.put(
                                  '$path/${Uri.encodeComponent(str(s['name']))}',
                                  body: {'name': n},
                                ),
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () async {
                              if (!await confirmDialog(
                                    context,
                                    title: 'Delete “${str(s['name'])}”?',
                                  ) ||
                                  !context.mounted) {
                                return;
                              }
                              await _run(
                                context,
                                ref,
                                path,
                                (api) => api.delete(
                                  '$path/${Uri.encodeComponent(str(s['name']))}',
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ];
      },
    );
  }
}

// -------------------------------------------------------------- feedback

class _FeedbackScreen extends ConsumerWidget {
  const _FeedbackScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final testimonials = ref.watch(_getProvider('/api/testimonials'));
    return _AdminPage(
      title: 'Feedback',
      path: '/api/feedback',
      builder: (context, ref, j) {
        final list = asJsonList(j['feedback']);
        final tlist = asJsonList(testimonials.value?['testimonials']);
        return [
          if (tlist.isNotEmpty) ...[
            const SectionHeader(
              'Testimonials',
              padding: EdgeInsets.fromLTRB(4, 8, 4, 10),
            ),
            for (final t in tlist)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        str(t['name'], 'Devotee'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(str(t['message'] ?? t['content'])),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (!boolean(t['is_approved']))
                            TextButton(
                              onPressed: () => _run(
                                context,
                                ref,
                                '/api/testimonials',
                                (api) => api.put(
                                  '/api/testimonials/${str(t['id'])}/approve',
                                ),
                                success: 'Approved',
                              ),
                              child: const Text('Approve'),
                            ),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                            ),
                            onPressed: () => _run(
                              context,
                              ref,
                              '/api/testimonials',
                              (api) => api.delete(
                                '/api/testimonials/${str(t['id'])}',
                              ),
                            ),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SectionHeader(
              'Messages',
              padding: EdgeInsets.fromLTRB(4, 14, 4, 10),
            ),
          ],
          _emptyIf(list.isEmpty, 'No feedback yet.'),
          for (final f in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            str(f['subject'], 'Feedback'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (integer(f['rating']) > 0)
                          Text(
                            '★' * integer(f['rating']),
                            style: const TextStyle(color: AppColors.goldDark),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      str(f['message']),
                      style: const TextStyle(height: 1.4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${str(f['name'])} · ${str(f['email'])} · '
                      '${timeAgo(date(f['created_at']))}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}

// ------------------------------------------------------------ settings

class _PlatformSettingsScreen extends ConsumerWidget {
  const _PlatformSettingsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = ref.watch(_getProvider('/api/admin/payouts/split-config'));
    final policy = ref.watch(_getProvider('/api/admin/cancellation-policy'));
    return _AdminPage(
      title: 'Settings',
      path: '/api/admin/signup-settings',
      builder: (context, ref, j) {
        final s = asJson(j['settings']);
        const labels = {
          'enable_priest_signup': 'Priests can sign up',
          'enable_astrologer_signup': 'Astrologers can sign up',
          'enable_shop_owner_signup': 'Shop owners can sign up',
        };
        final splitJ = split.value ?? const <String, dynamic>{};
        final rules = asJsonList(policy.value?['rules']);
        return [
          const SectionHeader(
            'Sign-ups',
            padding: EdgeInsets.fromLTRB(4, 8, 4, 10),
          ),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final e in labels.entries)
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      title: Text(e.value),
                      value: boolean(s[e.key], true),
                      onChanged: (v) => _run(
                        context,
                        ref,
                        '/api/admin/signup-settings',
                        (api) => api.put(
                          '/api/admin/signup-settings',
                          body: {...s, e.key: v},
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SectionHeader(
            'Platform fee & GST by provider',
            padding: EdgeInsets.fromLTRB(4, 22, 4, 10),
          ),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final e in splitJ.entries)
                  ListTile(
                    title: Text(titleCase(e.key.replaceAll('_', ' '))),
                    subtitle: Text(
                      'Fee ${dbl(asJson(e.value)['platform_fee_pct'])}% · '
                      'GST ${dbl(asJson(e.value)['gst_pct'])}%',
                    ),
                    trailing: const Icon(Icons.edit_rounded, size: 20),
                    onTap: () async {
                      final v = asJson(e.value);
                      final f = await _form(
                        context,
                        title: titleCase(e.key.replaceAll('_', ' ')),
                        fields: [
                          (
                            'platform_fee_pct',
                            'Platform fee %',
                            '${dbl(v['platform_fee_pct'])}',
                          ),
                          ('gst_pct', 'GST %', '${dbl(v['gst_pct'])}'),
                        ],
                      );
                      if (f == null || !context.mounted) return;
                      await _run(
                        context,
                        ref,
                        '/api/admin/payouts/split-config',
                        (api) => api.put(
                          '/api/admin/payouts/split-config',
                          body: {
                            ...splitJ,
                            e.key: {
                              'platform_fee_pct': dbl(f['platform_fee_pct']),
                              'gst_pct': dbl(f['gst_pct']),
                            },
                          },
                        ),
                        success: 'Saved',
                      );
                    },
                  ),
              ],
            ),
          ),
          if (rules.isNotEmpty) ...[
            const SectionHeader(
              'Booking cancellation policy',
              padding: EdgeInsets.fromLTRB(4, 22, 4, 10),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final r in rules)
                    ListTile(
                      title: Text(str(r['label'])),
                      trailing: Pill(
                        label: '${integer(r['refund_percent'])}% refund',
                        color: integer(r['refund_percent']) >= 100
                            ? AppColors.success
                            : integer(r['refund_percent']) == 0
                            ? AppColors.danger
                            : AppColors.goldDark,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ];
      },
    );
  }
}

class _SystemConfigScreen extends StatelessWidget {
  const _SystemConfigScreen();
  static const path = '/api/admin/system-config';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'System config',
      path: path,
      builder: (context, ref, j) {
        final cfg = asJson(j['config']);
        final byCat = <String, List<MapEntry<String, Json>>>{};
        for (final e in cfg.entries) {
          final v = asJson(e.value);
          byCat
              .putIfAbsent(str(v['category'], 'other'), () => [])
              .add(MapEntry(e.key, v));
        }
        Future<void> save(String key, Object value) => _run(
          context,
          ref,
          path,
          (api) => api.put('$path/$key', body: {'value': value}),
          success: 'Saved',
        );
        return [
          for (final e in byCat.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Text(
                titleCase(e.key.replaceAll('_', ' ')),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final item in e.value)
                    _ConfigRow(
                      configKey: item.key,
                      item: item.value,
                      onSave: (v) => save(item.key, v),
                    ),
                ],
              ),
            ),
          ],
        ];
      },
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({
    required this.configKey,
    required this.item,
    required this.onSave,
  });
  final String configKey;
  final Json item;
  final Future<void> Function(Object value) onSave;

  @override
  Widget build(BuildContext context) {
    final label = str(item['label'], configKey);
    final type = str(item['type']);
    final sensitive = boolean(item['sensitive']);
    final value = item['value'];
    final options = strList(item['options']);
    final desc = str(item['description']);

    if (type == 'boolean') {
      return Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          title: Text(label),
          subtitle: desc.isEmpty ? null : Text(desc),
          value: boolean(value),
          onChanged: onSave,
        ),
      );
    }
    final shown = sensitive
        ? (str(value).isEmpty ? 'Not set' : '••••••••')
        : (str(value).isEmpty ? 'Not set' : str(value));
    return ListTile(
      title: Text(label),
      subtitle: Text(
        shown,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: str(value).isEmpty && boolean(item['required'])
              ? AppColors.danger
              : AppColors.textSecondary,
        ),
      ),
      trailing: Icon(
        sensitive ? Icons.lock_rounded : Icons.edit_rounded,
        size: 18,
      ),
      onTap: () async {
        String? next;
        if (options.isNotEmpty) {
          next = await showModalBottomSheet<String>(
            context: context,
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final o in options)
                    ListTile(
                      title: Text(o),
                      trailing: o == str(value)
                          ? const Icon(
                              Icons.check_rounded,
                              color: AppColors.saffron,
                            )
                          : null,
                      onTap: () => Navigator.pop(ctx, o),
                    ),
                ],
              ),
            ),
          );
        } else {
          next = await promptText(
            context,
            title: label,
            hint: desc,
            initial: sensitive ? '' : str(value),
            keyboardType: type == 'number'
                ? const TextInputType.numberWithOptions(decimal: true)
                : null,
          );
        }
        if (next == null) return;
        await onSave(type == 'number' ? (num.tryParse(next) ?? next) : next);
      },
    );
  }
}

// ---------------------------------------------------------------- admins

class _AdminsScreen extends StatelessWidget {
  const _AdminsScreen();
  static const path = '/api/admin/admins';

  @override
  Widget build(BuildContext context) {
    return _AdminPage(
      title: 'Admins',
      path: path,
      fab: (context, ref) => FloatingActionButton(
        backgroundColor: AppColors.indigo,
        foregroundColor: Colors.white,
        onPressed: () async {
          final f = await _form(
            context,
            title: 'New admin',
            action: 'Create',
            fields: [
              ('name', 'Name', ''),
              ('email', 'Email', ''),
              ('password', 'Temporary password', ''),
            ],
          );
          if (f == null || f['email']!.isEmpty || !context.mounted) return;
          await _run(
            context,
            ref,
            path,
            (api) => api.post(path, body: {...f, 'role': 'admin'}),
            success: 'Admin created',
          );
        },
        child: const Icon(Icons.person_add_rounded),
      ),
      builder: (context, ref, j) {
        final list = asJsonList(j['admins']);
        return [
          for (final a in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Avatar(name: str(a['name'])),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            str(a['name']),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            str(a['email']),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Pill(
                            label: titleCase(
                              str(a['role']).replaceAll('_', ' '),
                            ),
                            color: str(a['role']) == 'super_admin'
                                ? AppColors.maroon
                                : AppColors.indigo,
                          ),
                        ],
                      ),
                    ),
                    if (str(a['role']) != 'super_admin') ...[
                      Switch(
                        value: boolean(a['is_active'], true),
                        onChanged: (v) => _run(
                          context,
                          ref,
                          path,
                          (api) => api.put(
                            '$path/${str(a['id'])}',
                            body: {'is_active': v},
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          if (!await confirmDialog(
                                context,
                                title: 'Remove ${str(a['name'])} as admin?',
                                confirmLabel: 'Remove',
                              ) ||
                              !context.mounted) {
                            return;
                          }
                          await _run(
                            context,
                            ref,
                            path,
                            (api) => api.delete('$path/${str(a['id'])}'),
                            success: 'Removed',
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}
