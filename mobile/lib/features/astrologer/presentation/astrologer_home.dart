import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/auth_controller.dart';
import '../../common/presentation/role_shell.dart';
import '../../video/video_room_screen.dart';
import '../data/astrologer_repository.dart';

final astrologerDashboardProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(astrologerRepositoryProvider).dashboard(),
);
final _callsProvider = FutureProvider.autoDispose<List<Json>>(
  (ref) => ref.watch(astrologerRepositoryProvider).calls(),
);
final _earningsProvider = FutureProvider.autoDispose.family<Json, String>(
  (ref, period) => ref.watch(astrologerRepositoryProvider).earnings(period),
);

/// Astrologer dashboard (`pages/dashboards/AstrologerDashboard.js`).
class AstrologerHome extends StatelessWidget {
  const AstrologerHome({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      title: 'Astrologer Dashboard',
      showChat: false,
      tabs: [
        ShellTab(
          label: context.tr('dashboard.overview', 'Overview'),
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          builder: (_) => const AstrologerOverviewTab(),
        ),
        ShellTab(
          label: 'Calls',
          icon: Icons.call_outlined,
          selectedIcon: Icons.call,
          builder: (_) => const _CallsTab(),
        ),
        ShellTab(
          label: 'Earnings',
          icon: Icons.currency_rupee,
          builder: (_) => const _EarningsTab(),
        ),
        ShellTab(
          label: context.tr('nav.profile', 'Profile'),
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          builder: (_) => const _ProfileTab(),
        ),
      ],
    );
  }
}

class AstrologerOverviewTab extends ConsumerStatefulWidget {
  const AstrologerOverviewTab({super.key, this.pollEvery});

  /// Interval for polling ringing calls; null in tests.
  final Duration? pollEvery;

  @override
  ConsumerState<AstrologerOverviewTab> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<AstrologerOverviewTab> {
  Timer? _poll;
  List<IncomingCall> _incoming = const [];
  bool? _available;
  bool _toggling = false;

  @override
  void initState() {
    super.initState();
    _checkCalls();
    _poll = Timer.periodic(
      widget.pollEvery ?? const Duration(seconds: 5),
      (_) => _checkCalls(),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _checkCalls() async {
    try {
      final calls =
          await ref.read(astrologerRepositoryProvider).incomingCalls();
      if (mounted) setState(() => _incoming = calls);
    } catch (_) {}
  }

  Future<void> _toggle(bool v) async {
    setState(() => _toggling = true);
    await runWithFeedback(context, () async {
      final r =
          await ref.read(astrologerRepositoryProvider).setAvailability(v);
      if (mounted) setState(() => _available = r);
    }, success: v ? 'You are online' : 'You are offline');
    if (mounted) setState(() => _toggling = false);
  }

  Future<void> _answer(IncomingCall c) async {
    final token = c.token;
    if (token == null || token.isEmpty) {
      showSnack(context, 'Call token unavailable; ask the devotee to retry.',
          error: true);
      return;
    }
    _poll?.cancel();
    await context.push(
      '/video',
      extra: VideoRoomArgs(
        authToken: token,
        userName:
            ref.read(authControllerProvider).value?.name ?? 'Astrologer',
        title: c.callerName,
        onLeave: (reason) async {
          await ref
              .read(astrologerRepositoryProvider)
              .endConsultation(c.callId, 'astrologer_ended');
        },
      ),
    );
    if (!mounted) return;
    ref.invalidate(astrologerDashboardProvider);
    _poll = Timer.periodic(
      widget.pollEvery ?? const Duration(seconds: 5),
      (_) => _checkCalls(),
    );
    await _checkCalls();
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(astrologerDashboardProvider);
    return RefreshableList(
      onRefresh: () async {
        await _checkCalls();
        ref.invalidate(astrologerDashboardProvider);
      },
      children: [
        for (final c in _incoming)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Card(
              color: AppColors.cosmicBg,
              child: ListTile(
                leading: const Icon(Icons.ring_volume, color: AppColors.gold),
                title: Text(
                  '${c.callerName} is calling',
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  '${rupees(c.ratePerMinute)}/min · ${c.status}',
                  style: const TextStyle(color: Colors.white70),
                ),
                trailing: FilledButton(
                  onPressed: () => _answer(c),
                  child: const Text('Answer'),
                ),
              ),
            ),
          ),
        AsyncView(
          value: value,
          onRetry: () => ref.invalidate(astrologerDashboardProvider),
          data: (d) {
            final profile = asJson(d['profile']);
            final s = asJson(d['stats']);
            final available = _available ?? boolean(profile['is_available']);
            final approval = str(profile['approval_status'], 'approved');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    child: SwitchListTile(
                      key: const Key('availability_switch'),
                      title: Text(available ? 'Online' : 'Offline'),
                      subtitle: Text(
                        approval == 'approved'
                            ? 'Devotees can call you while online'
                            : 'Profile ${titleCase(approval)} — an admin '
                                'must approve you before devotees see you.',
                      ),
                      value: available,
                      onChanged: _toggling ? null : _toggle,
                    ),
                  ),
                ),
                StatGrid(
                  children: [
                    StatTile(
                      label: "Today's calls",
                      value: '${integer(s['today_calls'])}',
                      icon: Icons.call,
                    ),
                    StatTile(
                      label: "Today's earnings",
                      value: rupees(dbl(s['today_earnings'])),
                      icon: Icons.currency_rupee,
                      color: AppColors.goldDark,
                    ),
                    StatTile(
                      label: 'This month',
                      value: rupees(dbl(s['month_earnings'])),
                      icon: Icons.calendar_month,
                      color: AppColors.maroon,
                    ),
                    StatTile(
                      label: 'Total minutes',
                      value: '${integer(s['total_minutes'])}',
                      icon: Icons.timer_outlined,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CallsTab extends ConsumerWidget {
  const _CallsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(_callsProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(_callsProvider),
      data: (list) => list.isEmpty
          ? const EmptyState(icon: Icons.call_outlined, message: 'No calls yet.')
          : RefreshableList(
              onRefresh: () => ref.refresh(_callsProvider.future),
              children: [
                for (final c in list)
                  ListTile(
                    leading: const Icon(Icons.call_received),
                    title: Text(str(asJson(c['other_party'])['name'], 'Devotee')),
                    subtitle: Text(
                      '${dateTime(date(c['started_at']))} · '
                      '${(dbl(c['duration_seconds']) / 60).ceil()} min',
                    ),
                    trailing: Text(
                      rupees(dbl(c['astrologer_earning'] ?? c['total_charged'])),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _EarningsTab extends ConsumerStatefulWidget {
  const _EarningsTab();

  @override
  ConsumerState<_EarningsTab> createState() => _EarningsTabState();
}

class _EarningsTabState extends ConsumerState<_EarningsTab> {
  String _period = 'week';

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(_earningsProvider(_period));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'day', label: Text('Today')),
            ButtonSegment(value: 'week', label: Text('Week')),
            ButtonSegment(value: 'month', label: Text('Month')),
          ],
          selected: {_period},
          onSelectionChanged: (s) => setState(() => _period = s.first),
        ),
        const SizedBox(height: 16),
        AsyncView(
          value: value,
          onRetry: () => ref.invalidate(_earningsProvider(_period)),
          data: (e) {
            final summary = asJson(e['summary']);
            return StatGrid(
              children: [
                StatTile(
                  label: 'Earnings',
                  value: rupees(dbl(summary['total_earnings'])),
                  icon: Icons.currency_rupee,
                  color: AppColors.goldDark,
                ),
                StatTile(
                  label: 'Calls',
                  value: '${integer(summary['total_calls'])}',
                  icon: Icons.call,
                ),
                StatTile(
                  label: 'Minutes',
                  value: '${integer(summary['total_minutes'])}',
                  icon: Icons.timer_outlined,
                ),
                StatTile(
                  label: 'Avg per call',
                  value: rupees(dbl(summary['avg_earning_per_call'])),
                  icon: Icons.trending_up,
                  color: AppColors.maroon,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ProfileTab extends ConsumerStatefulWidget {
  const _ProfileTab();

  @override
  ConsumerState<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<_ProfileTab> {
  final _rate = TextEditingController();
  final _exp = TextEditingController();
  final _specs = TextEditingController();
  final _langs = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(astrologerRepositoryProvider).profile().then((p) {
      if (!mounted) return;
      setState(() {
        _rate.text = dbl(p['rate_per_minute'], 10).toStringAsFixed(0);
        _exp.text = '${integer(p['experience_years'])}';
        _specs.text = strList(p['specializations']).join(', ');
        _langs.text = strList(p['languages']).join(', ');
        _loaded = true;
      });
    }).catchError((Object e) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    for (final c in [_rate, _exp, _specs, _langs]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _split(String s) =>
      s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _save() async {
    setState(() => _saving = true);
    await runWithFeedback(
      context,
      () => ref.read(astrologerRepositoryProvider).updateProfile({
        'rate_per_minute': double.tryParse(_rate.text) ?? 10,
        'experience_years': int.tryParse(_exp.text) ?? 0,
        'specializations': _split(_specs.text),
        'languages': _split(_langs.text),
      }),
      success: 'Profile saved',
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _rate,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Rate per minute (₹)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _exp,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Years of experience'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _specs,
          decoration: const InputDecoration(
            labelText: 'Specializations (comma separated)',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _langs,
          decoration: const InputDecoration(
            labelText: 'Languages (comma separated)',
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(context.tr('common.save', 'Save')),
        ),
      ],
    );
  }
}
