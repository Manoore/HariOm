import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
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
  (ref, args) => ref.watch(devoteeRepositoryProvider).slots(args.$1, args.$2),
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
      showSnack(context, 'Please enter the address for the home visit',
          error: true);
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
    final days = List.generate(
      14,
      (i) => DateTime(t.year, t.month, t.day + i),
    );
    final slots = ref.watch(_slotsProvider((widget.args.priest.id, _day)));

    return Scaffold(
      appBar: AppBar(title: Text('Book ${s.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(s.name),
              subtitle: Text(widget.args.priest.name),
              trailing: Text(
                rupees(s.price),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.saffronDark,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Date', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SizedBox(
            height: 72,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final d in days)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(DateFormat('EEE').format(d)),
                          Text(
                            DateFormat('d MMM').format(d),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      selected: d == _day,
                      onSelected: (_) => setState(() {
                        _day = d;
                        _slot = null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Time slot', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          AsyncView(
            value: slots,
            onRetry: () => ref.invalidate(_slotsProvider),
            data: (list) => list.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No slots available on this day.'),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final sl in list)
                        ChoiceChip(
                          label: Text(sl.label),
                          selected: _slot?.start == sl.start,
                          onSelected: (_) => setState(() => _slot = sl),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'online',
                label: Text('Online'),
                icon: Icon(Icons.videocam_outlined),
              ),
              ButtonSegment(
                value: 'home_visit',
                label: Text('Home visit'),
                icon: Icon(Icons.home_outlined),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (v) => setState(() => _type = v.first),
          ),
          if (_type == 'home_visit') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Address'),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Notes for the priest (optional)',
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _submitting ? null : _book,
            child: _submitting
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Confirm & Pay'),
          ),
          const SizedBox(height: 8),
          Text(
            'Platform fee and GST are added at payment, as on the website.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }
}
