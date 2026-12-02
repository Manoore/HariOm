import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/widgets/common.dart';
import '../data/priest_repository.dart';

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Weekly online-slot editor (`priest/components/AvailabilityTab.js`).
/// Saves `{online_slots: [{day, start, end}], blocked_dates,
/// default_duration}` via `POST /api/priest/availability`.
class AvailabilityScreen extends ConsumerStatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  ConsumerState<AvailabilityScreen> createState() => _AvailabilityState();
}

class _DayRow {
  _DayRow(this.day, {this.enabled = false, this.start = '09:00', this.end = '18:00'});
  final String day;
  bool enabled;
  String start;
  String end;
}

class _AvailabilityState extends ConsumerState<AvailabilityScreen> {
  List<_DayRow>? _rows;
  Json _raw = const {};
  int _duration = 60;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await ref.read(priestRepositoryProvider).availability();
      final slots = asJsonList(a['online_slots']);
      setState(() {
        _raw = a;
        _duration = integer(a['default_duration'], 60);
        _rows = [
          for (final d in _days)
            () {
              final s = slots.where((x) => str(x['day']) == d).firstOrNull;
              return _DayRow(
                d,
                enabled: s != null,
                start: s == null ? '09:00' : str(s['start'], '09:00'),
                end: s == null ? '18:00' : str(s['end'], '18:00'),
              );
            }(),
        ];
      });
    } catch (e) {
      setState(() => _error = ApiException.messageOf(e));
    }
  }

  Future<void> _pick(_DayRow r, bool start) async {
    final cur = (start ? r.start : r.end).split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(cur[0]) ?? 9,
        minute: int.tryParse(cur.length > 1 ? cur[1] : '0') ?? 0,
      ),
    );
    if (t == null) return;
    final v =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => start ? r.start = v : r.end = v);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runWithFeedback(
      context,
      () => ref.read(priestRepositoryProvider).saveAvailability({
        'online_slots': [
          for (final r in _rows!)
            if (r.enabled) {'day': r.day, 'start': r.start, 'end': r.end},
        ],
        'offline_slots': _raw['offline_slots'] ?? const [],
        'blocked_dates': _raw['blocked_dates'] ?? const [],
        'default_duration': _duration,
      }),
      success: 'Availability saved',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Availability'),
        actions: [
          TextButton(
            onPressed: rows == null || _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  children: [
                    ListTile(
                      title: const Text('Slot length'),
                      trailing: DropdownButton<int>(
                        value: _duration,
                        items: const [30, 45, 60, 90, 120]
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text('$m min'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _duration = v ?? 60),
                      ),
                    ),
                    const Divider(),
                    for (final r in rows)
                      SwitchListTile(
                        title: Text(r.day),
                        subtitle: r.enabled
                            ? Row(
                                children: [
                                  TextButton(
                                    onPressed: () => _pick(r, true),
                                    child: Text(r.start),
                                  ),
                                  const Text('–'),
                                  TextButton(
                                    onPressed: () => _pick(r, false),
                                    child: Text(r.end),
                                  ),
                                ],
                              )
                            : const Text('Unavailable'),
                        value: r.enabled,
                        onChanged: (v) => setState(() => r.enabled = v),
                      ),
                  ],
                ),
    );
  }
}
