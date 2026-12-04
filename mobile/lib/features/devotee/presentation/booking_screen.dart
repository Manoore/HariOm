import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/models.dart';
import '../../payments/pay_flow.dart';
import '../data/devotee_repository.dart';

class BookingArgs {
  const BookingArgs({required this.priest, required this.service});
  final Priest priest;
  final PriestService service;
}

final _slotsProvider = FutureProvider.autoDispose
    .family<List<TimeSlot>, (String, DateTime)>(
      (ref, args) =>
          ref.watch(devoteeRepositoryProvider).slots(args.$1, args.$2),
    );

/// Puja booking: pick a day and slot, then pay with Razorpay
/// (`components/Booking/SlotPicker.js` + booking flow in
/// `DevoteeDashboard.js`).
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.args});
  final BookingArgs args;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  late DateTime _day;
  TimeSlot? _slot;
  String _type = 'online';
  final _address = TextEditingController();
  final _notes = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
    final lt = widget.args.service.locationType;
    if (lt == 'home_visit' || lt == 'offline') _type = 'home_visit';
  }

  @override
  void dispose() {
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    final slot = _slot;
    if (slot == null) {
      showSnack(context, 'Please choose a time slot', error: true);
      return;
    }
    if (_type == 'home_visit' && _address.text.trim().isEmpty) {
      showSnack(
        context,
        'Please enter the address for the home visit',
        error: true,
      );
      return;
    }
    setState(() => _submitting = true);
    final repo = ref.read(devoteeRepositoryProvider);
    try {
      final intent = await repo.createBooking(
        priestId: widget.args.priest.id,
        serviceName: widget.args.service.name,
        day: _day,
        slot: slot,
        bookingType: _type,
        address: _address.text.trim(),
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      final ok = await payAndConfirm(
        context,
        ref,
        intent: intent,
        description: '${widget.args.service.name} — ${widget.args.priest.name}',
        confirm: (r) =>
            repo.confirmBookingPayment(intent.referenceId, r.paymentId),
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      if (ok) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.check_circle, color: AppColors.success),
            title: const Text('Booking confirmed'),
            content: Text(
              '${widget.args.service.name} with ${widget.args.priest.name}\n'
              '${DateFormat('EEE d MMM').format(_day)}, ${slot.label}',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (mounted) context.go('/devotee/bookings');
      } else {
        // The pending booking stays on the server; payment can't be resumed
        // from the app yet (same as the web).
        ref.invalidate(_slotsProvider);
      }
    } catch (e) {
      if (mounted) showSnack(context, ApiException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.args.service;
    final t = _today;
    final days = List.generate(14, (i) => DateTime(t.year, t.month, t.day + i));
    final slots = ref.watch(_slotsProvider((widget.args.priest.id, _day)));

    return Scaffold(
      appBar: AppBar(title: const Text('Book a puja')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _SummaryHero(service: s, priest: widget.args.priest).enter(),
          const _StepTitle(
            icon: Icons.calendar_month_rounded,
            text: 'Choose a date',
          ),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: days.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _DayTile(
                day: days[i],
                today: i == 0,
                selected: days[i] == _day,
                onTap: () => setState(() {
                  _day = days[i];
                  _slot = null;
                }),
              ),
            ),
          ),
          const _StepTitle(icon: Icons.schedule_rounded, text: 'Pick a time'),
          AsyncView(
            value: slots,
            onRetry: () => ref.invalidate(_slotsProvider),
            loading: const SkeletonList(count: 1, itemHeight: 48),
            data: (list) => list.isEmpty
                ? const SoftCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_busy_rounded,
                          color: AppColors.textSecondary,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No slots available on this day.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, box) {
                      final w = (box.maxWidth - 20) / 3;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final sl in list)
                            SizedBox(
                              width: w,
                              child: _ChoiceTile(
                                label: sl.label,
                                selected: _slot?.start == sl.start,
                                onTap: () => setState(() => _slot = sl),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
          ),
          const _StepTitle(icon: Icons.place_rounded, text: 'Where'),
          Row(
            children: [
              Expanded(
                child: _ModeCard(
                  icon: Icons.videocam_rounded,
                  title: 'Online',
                  subtitle: 'Video call',
                  color: AppColors.indigo,
                  selected: _type == 'online',
                  onTap: () => setState(() => _type = 'online'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ModeCard(
                  icon: Icons.home_rounded,
                  title: 'Home visit',
                  subtitle: 'Priest comes to you',
                  color: AppColors.peacock,
                  selected: _type == 'home_visit',
                  onTap: () => setState(() => _type = 'home_visit'),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _type == 'home_visit'
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextField(
                      controller: _address,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Address',
                        prefixIcon: Icon(Icons.home_work_outlined),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Notes for the priest (optional)',
              prefixIcon: Icon(Icons.edit_note_rounded),
            ),
          ),
          const SizedBox(height: 14),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_rounded,
                size: 14,
                color: AppColors.textSecondary,
              ),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Platform fee and GST are added at payment, as on the website.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _slot == null
                        ? DateFormat('EEE d MMM').format(_day)
                        : '${DateFormat('EEE d MMM').format(_day)} · ${_slot!.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    rupees(s.price),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 190,
              child: GradientButton(
                label: 'Confirm & Pay',
                loading: _submitting,
                onPressed: _book,
              ),
            ),
          ],
        ),
      ),
    );
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }
}

class _SummaryHero extends StatelessWidget {
  const _SummaryHero({required this.service, required this.priest});
  final PriestService service;
  final Priest priest;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.templeGradient,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        boxShadow: AppColors.softShadow(AppColors.maroon),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.local_fire_department_rounded,
              color: AppColors.gold,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'with ${priest.name}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                ),
                if (service.duration.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Pill(
                    label: service.duration,
                    icon: Icons.schedule_rounded,
                    color: AppColors.gold,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.saffronDark),
          const SizedBox(width: 8),
          Text(text, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.day,
    required this.today,
    required this.selected,
    required this.onTap,
  });
  final DateTime day;
  final bool today;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.textPrimary;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 64,
        decoration: BoxDecoration(
          color: selected ? null : Colors.white,
          gradient: selected ? AppColors.saffronGradient : null,
          borderRadius: BorderRadius.circular(18),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.sindoor.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ]
              : AppColors.softShadow(),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              today ? 'Today' : DateFormat('EEE').format(day),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white70 : AppColors.textSecondary,
              ),
            ),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            Text(
              DateFormat('MMM').format(day),
              style: TextStyle(fontSize: 12, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? null : Colors.white,
          gradient: selected ? AppColors.saffronGradient : null,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppColors.softShadow(),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 2,
          ),
          boxShadow: AppColors.softShadow(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(icon: icon, color: color, size: 38),
                const Spacer(),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: selected ? 1 : 0,
                  child: Icon(Icons.check_circle_rounded, color: color),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
