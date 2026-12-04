import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../../auth/application/auth_controller.dart';
import '../../common/presentation/approval_banner.dart';
import '../../common/presentation/role_shell.dart';
import '../../video/video_room_screen.dart';
import '../data/priest_repository.dart';
import 'availability_screen.dart';
import 'priest_studio.dart';

final priestAnalyticsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(priestRepositoryProvider).analytics(),
);
final priestProfileProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(priestRepositoryProvider).profile(),
);
final priestBookingsProvider = FutureProvider.autoDispose<List<Booking>>(
  (ref) => ref.watch(priestRepositoryProvider).bookings(),
);
final priestClassesProvider = FutureProvider.autoDispose<List<VedicClass>>(
  (ref) => ref.watch(priestRepositoryProvider).classes(),
);
final priestServicesProvider = FutureProvider.autoDispose<List<PriestService>>(
  (ref) => ref.watch(priestRepositoryProvider).services(),
);

/// Priest dashboard (`pages/dashboards/PriestDashboard.js`).
class PriestHome extends StatelessWidget {
  const PriestHome({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      title: 'Priest Dashboard',
      tabs: [
        ShellTab(
          label: context.tr('dashboard.overview', 'Overview'),
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          builder: (_) => const _OverviewTab(),
        ),
        ShellTab(
          label: context.tr('nav.bookings', 'Bookings'),
          icon: Icons.event_note_outlined,
          selectedIcon: Icons.event_note,
          builder: (_) => const PriestBookingsTab(),
        ),
        ShellTab(
          label: context.tr('nav.classes', 'Classes'),
          icon: Icons.school_outlined,
          selectedIcon: Icons.school,
          builder: (_) => const _ClassesTab(),
        ),
        ShellTab(
          label: 'Services',
          icon: Icons.local_florist_outlined,
          selectedIcon: Icons.local_florist,
          builder: (_) => const _ServicesTab(),
        ),
        ShellTab(
          label: 'Studio',
          icon: Icons.auto_awesome_mosaic_outlined,
          selectedIcon: Icons.auto_awesome_mosaic_rounded,
          builder: (_) => const PriestStudioTab(),
        ),
      ],
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final value = ref.watch(priestAnalyticsProvider);
    return RefreshableList(
      onRefresh: () {
        ref.invalidate(priestProfileProvider);
        return ref.refresh(priestAnalyticsProvider.future);
      },
      children: [
        GreetingBanner(
          title:
              '${context.tr('dashboard.namaste', 'Namaste')}, '
              '${user?.name ?? ''}',
          subtitle: 'Your seva at a glance',
        ),
        if (ref.watch(priestProfileProvider).value case final p?)
          ApprovalBanner(profile: p, what: 'your profile'),
        const SizedBox(height: 12),
        AsyncView(
          value: value,
          onRetry: () => ref.invalidate(priestAnalyticsProvider),
          data: (a) {
            final s = asJson(a['stats']);
            final recent = asJsonList(a['recent_bookings']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StatGrid(
                  children: [
                    StatTile(
                      label: 'Pending bookings',
                      value: '${integer(s['pending_bookings'])}',
                      icon: Icons.hourglass_top,
                    ),
                    StatTile(
                      label: 'Confirmed',
                      value: '${integer(s['confirmed_bookings'])}',
                      icon: Icons.event_available,
                      color: AppColors.success,
                    ),
                    StatTile(
                      label: 'This month',
                      value: rupees(dbl(s['monthly_earnings'])),
                      icon: Icons.currency_rupee,
                      color: AppColors.goldDark,
                    ),
                    StatTile(
                      label: 'Total earnings',
                      value: rupees(dbl(s['total_earnings'])),
                      icon: Icons.savings_outlined,
                      color: AppColors.maroon,
                    ),
                    StatTile(
                      label: 'Students',
                      value: '${integer(s['total_students'])}',
                      icon: Icons.groups_outlined,
                    ),
                    StatTile(
                      label: 'Rating',
                      value:
                          '★ ${dbl(s['avg_rating']).toStringAsFixed(1)} '
                          '(${integer(s['total_reviews'])})',
                      icon: Icons.star_outline,
                      color: AppColors.goldDark,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: const Text('Manage availability'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AvailabilityScreen(),
                      ),
                    ),
                  ),
                ),
                const SectionTitle('Recent bookings'),
                if (recent.isEmpty)
                  const EmptyState(message: 'No bookings yet.'),
                for (final b in recent)
                  ListTile(
                    title: Text(str(b['service_name'])),
                    subtitle: Text(shortDate(date(b['date']))),
                    trailing: StatusChip(str(b['status'])),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class PriestBookingsTab extends ConsumerWidget {
  const PriestBookingsTab({super.key});

  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    Booking b,
    String status,
  ) async {
    final ok = await runWithFeedback(
      context,
      () => ref.read(priestRepositoryProvider).setBookingStatus(b.id, status),
      success: 'Booking ${titleCase(status).toLowerCase()}',
    );
    if (ok) {
      ref
        ..invalidate(priestBookingsProvider)
        ..invalidate(priestAnalyticsProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(priestBookingsProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(priestBookingsProvider),
      data: (list) => list.isEmpty
          ? const EmptyState(
              icon: Icons.event_note_outlined,
              message: 'No bookings yet.',
            )
          : RefreshableList(
              onRefresh: () => ref.refresh(priestBookingsProvider.future),
              padding: const EdgeInsets.all(16),
              children: [
                for (final b in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      key: Key('priest_booking_${b.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    b.serviceName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                                StatusChip(b.status),
                              ],
                            ),
                            Text(
                              '${b.userName}'
                              '${b.userPhone != null ? ' · ${b.userPhone}' : ''}',
                            ),
                            Text(
                              '${shortDate(b.bookingDate)}'
                              '${b.slotStart != null ? ', ${b.slotStart}' : ''}'
                              ' · ${titleCase(b.bookingType)} · '
                              '${rupees(b.price)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (b.address != null && b.address!.isNotEmpty)
                              Text('Address: ${b.address}'),
                            if (b.notes != null && b.notes!.isNotEmpty)
                              Text('Notes: ${b.notes}'),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              alignment: WrapAlignment.end,
                              children: [
                                if (b.status == 'pending')
                                  FilledButton(
                                    onPressed: () =>
                                        _set(context, ref, b, 'confirmed'),
                                    child: const Text('Accept'),
                                  ),
                                if (b.status == 'confirmed')
                                  FilledButton(
                                    onPressed: () =>
                                        _set(context, ref, b, 'completed'),
                                    child: const Text('Mark completed'),
                                  ),
                                if (b.status == 'pending' ||
                                    b.status == 'confirmed')
                                  OutlinedButton(
                                    onPressed: () async {
                                      final ok = await confirmDialog(
                                        context,
                                        title: 'Decline this booking?',
                                        confirmLabel: 'Decline',
                                      );
                                      if (ok && context.mounted) {
                                        await _set(
                                          context,
                                          ref,
                                          b,
                                          'cancelled',
                                        );
                                      }
                                    },
                                    child: const Text('Decline'),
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

class _ClassesTab extends ConsumerWidget {
  const _ClassesTab();

  Future<void> _startClass(
    BuildContext context,
    WidgetRef ref,
    VedicClass c,
  ) async {
    if (c.isFree) {
      if (c.meetingLink.isNotEmpty) {
        await launchUrl(
          Uri.parse(c.meetingLink),
          mode: LaunchMode.externalApplication,
        );
      } else {
        showSnack(context, 'Add a meeting link for free classes.');
      }
      return;
    }
    try {
      final r = await ref.read(priestRepositoryProvider).createClassRoom(c.id);
      final token = str(r['priest_token'] ?? r['token']);
      if (!context.mounted) return;
      await context.push(
        '/video',
        extra: VideoRoomArgs(
          authToken: token,
          userName: ref.read(authControllerProvider).value?.name ?? 'Teacher',
          title: c.title,
        ),
      );
    } on ApiException catch (e) {
      if (!context.mounted) return;
      showSnack(
        context,
        e.isNotFound
            ? 'In-app class rooms need a backend update (see README).'
            : e.message,
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(priestClassesProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New class'),
        onPressed: () async {
          final created = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const _NewClassScreen()),
          );
          if (created == true) ref.invalidate(priestClassesProvider);
        },
      ),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(priestClassesProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.school_outlined,
                message: 'You have not created any classes yet.',
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(priestClassesProvider.future),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final c in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          title: Text(c.title),
                          subtitle: Text(
                            '${dateTime(c.scheduleTime)}\n'
                            '${c.enrolledCount}/${c.maxStudents} enrolled · '
                            '${c.isFree ? 'Free' : rupees(c.price)}',
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'start') {
                                await _startClass(context, ref, c);
                              } else if (v == 'delete') {
                                final ok = await confirmDialog(
                                  context,
                                  title: 'Delete "${c.title}"?',
                                  confirmLabel: 'Delete',
                                );
                                if (!ok || !context.mounted) return;
                                final done = await runWithFeedback(
                                  context,
                                  () => ref
                                      .read(priestRepositoryProvider)
                                      .deleteClass(c.id),
                                );
                                if (done) ref.invalidate(priestClassesProvider);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'start',
                                child: Text('Start class'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _NewClassScreen extends ConsumerStatefulWidget {
  const _NewClassScreen();

  @override
  ConsumerState<_NewClassScreen> createState() => _NewClassScreenState();
}

class _NewClassScreenState extends ConsumerState<_NewClassScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _category = TextEditingController(text: 'General');
  final _price = TextEditingController(text: '0');
  final _max = TextEditingController(text: '50');
  final _duration = TextEditingController(text: '60');
  final _link = TextEditingController();
  DateTime _when = DateTime.now().add(const Duration(days: 1));
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _title,
      _desc,
      _category,
      _price,
      _max,
      _duration,
      _link,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickWhen() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (t == null) return;
    setState(() => _when = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final price = double.tryParse(_price.text) ?? 0;
    final ok = await runWithFeedback(
      context,
      () => ref.read(priestRepositoryProvider).createClass({
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category.text.trim(),
        'schedule_time': _when.toUtc().toIso8601String(),
        'duration_minutes': int.tryParse(_duration.text) ?? 60,
        'price': price,
        'is_free': price == 0,
        'max_students': int.tryParse(_max.text) ?? 50,
        'meeting_link': _link.text.trim(),
      }),
      success: 'Class created',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    String? req(String? v) => v == null || v.trim().isEmpty ? 'Required' : null;
    return Scaffold(
      appBar: AppBar(title: const Text('New class')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: req,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(dateTime(_when)),
              trailing: TextButton(
                onPressed: _pickWhen,
                child: const Text('Change'),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (min)',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max students',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Price (₹, 0 = free)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _link,
              decoration: const InputDecoration(
                labelText: 'Meeting link (free classes)',
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Create class'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServicesTab extends ConsumerWidget {
  const _ServicesTab();

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    PriestService? existing,
  ]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ServiceForm(existing: existing),
    );
    if (saved == true) ref.invalidate(priestServicesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(priestServicesProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add service'),
        onPressed: () => _edit(context, ref),
      ),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(priestServicesProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.local_florist_outlined,
                message: 'Add the pujas you perform so devotees can book.',
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(priestServicesProvider.future),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final s in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          title: Text(s.name),
                          subtitle: Text(
                            '${rupees(s.price)} · ${s.durationMinutes} min · '
                            '${titleCase(s.locationType)}',
                          ),
                          onTap: () => _edit(context, ref, s),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final ok = await confirmDialog(
                                context,
                                title: 'Delete ${s.name}?',
                                confirmLabel: 'Delete',
                              );
                              if (!ok || !context.mounted) return;
                              final done = await runWithFeedback(
                                context,
                                () => ref
                                    .read(priestRepositoryProvider)
                                    .deleteService(s.id),
                              );
                              if (done) ref.invalidate(priestServicesProvider);
                            },
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _ServiceForm extends ConsumerStatefulWidget {
  const _ServiceForm({this.existing});
  final PriestService? existing;

  @override
  ConsumerState<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends ConsumerState<_ServiceForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _desc = TextEditingController(text: widget.existing?.description);
  late final _price = TextEditingController(
    text: widget.existing?.price.toStringAsFixed(0),
  );
  late final _minutes = TextEditingController(
    text: '${widget.existing?.durationMinutes ?? 60}',
  );
  late final _samagri = TextEditingController(
    text: widget.existing?.samagri.join(', '),
  );
  late String _location = widget.existing?.locationType ?? 'online';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _desc, _price, _minutes, _samagri]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final minutes = int.tryParse(_minutes.text) ?? 60;
    final svc = PriestService(
      id: widget.existing?.id ?? '',
      name: _name.text.trim(),
      description: _desc.text.trim(),
      price: double.tryParse(_price.text) ?? 0,
      duration: '$minutes minutes',
      durationMinutes: minutes,
      locationType: _location,
      category: widget.existing?.category ?? 'general',
      samagri: _samagri.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(),
    );
    final repo = ref.read(priestRepositoryProvider);
    final ok = await runWithFeedback(
      context,
      () => widget.existing == null
          ? repo.addService(svc)
          : repo.updateService(widget.existing!.id, svc),
      success: 'Service saved',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'Add service' : 'Edit service',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Puja name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Price (₹)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (min)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _location,
              decoration: const InputDecoration(labelText: 'Where'),
              items: const [
                DropdownMenuItem(value: 'online', child: Text('Online')),
                DropdownMenuItem(
                  value: 'home_visit',
                  child: Text('Home visit'),
                ),
                DropdownMenuItem(value: 'temple', child: Text('Temple')),
                DropdownMenuItem(value: 'both', child: Text('Online & home')),
              ],
              onChanged: (v) => setState(() => _location = v ?? 'online'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _samagri,
              decoration: const InputDecoration(
                labelText: 'Samagri (comma separated)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.tr('common.save', 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}
