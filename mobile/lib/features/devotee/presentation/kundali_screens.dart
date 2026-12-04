import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/temple_loader.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/content_models.dart';
import '../data/content_repository.dart';

/// Well-known places, so a chart can be made even when place search is
/// unavailable. (lat, lng)
const _cities = <BirthPlace>[
  BirthPlace('New Delhi', 28.6139, 77.2090),
  BirthPlace('Mumbai', 19.0760, 72.8777),
  BirthPlace('Bengaluru', 12.9716, 77.5946),
  BirthPlace('Chennai', 13.0827, 80.2707),
  BirthPlace('Kolkata', 22.5726, 88.3639),
  BirthPlace('Hyderabad', 17.3850, 78.4867),
  BirthPlace('Pune', 18.5204, 73.8567),
  BirthPlace('Ahmedabad', 23.0225, 72.5714),
  BirthPlace('Jaipur', 26.9124, 75.7873),
  BirthPlace('Lucknow', 26.8467, 80.9462),
  BirthPlace('Varanasi', 25.3176, 82.9739),
  BirthPlace('Ayodhya', 26.7922, 82.1998),
  BirthPlace('Haridwar', 29.9457, 78.1642),
  BirthPlace('Rishikesh', 30.0869, 78.2676),
  BirthPlace('Prayagraj', 25.4358, 81.8463),
  BirthPlace('Ujjain', 23.1765, 75.7885),
  BirthPlace('Patna', 25.5941, 85.1376),
  BirthPlace('Bhopal', 23.2599, 77.4126),
  BirthPlace('Indore', 22.7196, 75.8577),
  BirthPlace('Nagpur', 21.1458, 79.0882),
  BirthPlace('Surat', 21.1702, 72.8311),
  BirthPlace('Chandigarh', 30.7333, 76.7794),
  BirthPlace('Amritsar', 31.6340, 74.8723),
  BirthPlace('Guwahati', 26.1445, 91.7362),
  BirthPlace('Bhubaneswar', 20.2961, 85.8245),
  BirthPlace('Puri', 19.8135, 85.8312),
  BirthPlace('Visakhapatnam', 17.6868, 83.2185),
  BirthPlace('Vijayawada', 16.5062, 80.6480),
  BirthPlace('Tirupati', 13.6288, 79.4192),
  BirthPlace('Madurai', 9.9252, 78.1198),
  BirthPlace('Coimbatore', 11.0168, 76.9558),
  BirthPlace('Kochi', 9.9312, 76.2673),
  BirthPlace('Thiruvananthapuram', 8.5241, 76.9366),
  BirthPlace('Mysuru', 12.2958, 76.6394),
  BirthPlace('Mangaluru', 12.9141, 74.8560),
  BirthPlace('Goa (Panaji)', 15.4909, 73.8278),
  BirthPlace('Kathmandu', 27.7172, 85.3240),
  BirthPlace('London', 51.5072, -0.1276),
  BirthPlace('New York', 40.7128, -74.0060),
  BirthPlace('San Francisco', 37.7749, -122.4194),
  BirthPlace('Toronto', 43.6532, -79.3832),
  BirthPlace('Dubai', 25.2048, 55.2708),
  BirthPlace('Singapore', 1.3521, 103.8198),
  BirthPlace('Sydney', -33.8688, 151.2093),
];

const _planetHindi = {
  'Sun': 'Su',
  'Moon': 'Mo',
  'Mars': 'Ma',
  'Mercury': 'Me',
  'Jupiter': 'Ju',
  'Venus': 'Ve',
  'Saturn': 'Sa',
  'Rahu': 'Ra',
  'Ketu': 'Ke',
};

const _rashiHindi = {
  'Aries': 'Mesha',
  'Taurus': 'Vrishabha',
  'Gemini': 'Mithuna',
  'Cancer': 'Karka',
  'Leo': 'Simha',
  'Virgo': 'Kanya',
  'Libra': 'Tula',
  'Scorpio': 'Vrishchika',
  'Sagittarius': 'Dhanu',
  'Capricorn': 'Makara',
  'Aquarius': 'Kumbha',
  'Pisces': 'Meena',
};

/// Birth details for one person.
class BirthDetails {
  const BirthDetails({this.name = '', this.date, this.time, this.place});
  final String name;
  final DateTime? date;
  final TimeOfDay? time;
  final BirthPlace? place;

  bool get complete => date != null && time != null && place != null;

  DateTime get moment =>
      DateTime(date!.year, date!.month, date!.day, time!.hour, time!.minute);

  BirthDetails copyWith({
    String? name,
    DateTime? date,
    TimeOfDay? time,
    BirthPlace? place,
  }) => BirthDetails(
    name: name ?? this.name,
    date: date ?? this.date,
    time: time ?? this.time,
    place: place ?? this.place,
  );

  Json toJson() => {
    'name': name,
    if (date != null) 'date': date!.toIso8601String(),
    if (time != null) 'time': '${time!.hour}:${time!.minute}',
    if (place != null)
      'place': {'name': place!.name, 'lat': place!.lat, 'lng': place!.lng},
  };

  static BirthDetails fromJson(Json j) {
    final t = str(j['time']).split(':');
    final p = asJson(j['place']);
    return BirthDetails(
      name: str(j['name']),
      date: DateTime.tryParse(str(j['date'])),
      time: t.length == 2
          ? TimeOfDay(hour: integer(t[0]), minute: integer(t[1]))
          : null,
      place: p.isEmpty
          ? null
          : BirthPlace(str(p['name']), dbl(p['lat']), dbl(p['lng'])),
    );
  }
}

const _prefsKey = 'kundali.birthDetails';

/// Kundali: your birth chart, and matching for marriage.
class KundaliScreen extends StatelessWidget {
  const KundaliScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Kundali'),
          bottom: const TabBar(
            indicatorColor: AppColors.indigo,
            labelColor: AppColors.indigo,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle: TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: 'Birth chart'),
              Tab(text: 'Matching'),
            ],
          ),
        ),
        body: const TabBarView(children: [_BirthChartTab(), _MatchingTab()]),
      ),
    );
  }
}

// ========================================================== birth chart

class _BirthChartTab extends ConsumerStatefulWidget {
  const _BirthChartTab();

  @override
  ConsumerState<_BirthChartTab> createState() => _BirthChartTabState();
}

class _BirthChartTabState extends ConsumerState<_BirthChartTab>
    with AutomaticKeepAliveClientMixin {
  BirthDetails _details = const BirthDetails();
  Kundali? _result;
  bool _loading = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Bring back the last birth details so returning users skip the form.
    SharedPreferences.getInstance().then((p) {
      final raw = p.getString(_prefsKey);
      if (raw == null || !mounted) return;
      try {
        setState(
          () => _details = BirthDetails.fromJson(asJson(jsonDecode(raw))),
        );
      } catch (_) {}
    });
  }

  Future<void> _generate() async {
    if (!_details.complete) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final k = await ref
          .read(contentRepositoryProvider)
          .kundali(_details.moment, _details.place!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_details.toJson()));
      if (mounted) setState(() => _result = k);
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _error = e is StateError ? e.message : ApiException.messageOf(e),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final r = _result;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (r == null) ...[
          const _CosmicIntro(
            title: 'Your Janma Kundali',
            body:
                'Enter your birth date, time and place to see your Lagna, '
                'Rashi, Nakshatra and where each graha sat when you were born.',
          ).enter(),
          const SizedBox(height: 16),
          _BirthForm(
            details: _details,
            onChanged: (d) => setState(() => _details = d),
          ).enter(index: 1),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: TempleLoader(size: 96, message: 'Reading the stars…'),
            )
          else
            GradientButton(
              label: 'Generate kundali',
              icon: Icons.auto_awesome_rounded,
              gradient: AppColors.cosmicGradient,
              onPressed: _details.complete ? _generate : null,
            ),
        ] else ...[
          _KundaliResult(details: _details, kundali: r),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => setState(() => _result = null),
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Change birth details'),
          ),
        ],
      ],
    );
  }
}

class _CosmicIntro extends StatelessWidget {
  const _CosmicIntro({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.cosmicGradient,
        borderRadius: BorderRadius.circular(26),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            right: -60,
            top: -60,
            child: Mandala(size: 190, color: AppColors.cosmicAccent),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 80),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: const TextStyle(color: Colors.white70, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BirthForm extends StatelessWidget {
  const _BirthForm({
    required this.details,
    required this.onChanged,
    this.title,
    this.showName = false,
  });

  final BirthDetails details;
  final ValueChanged<BirthDetails> onChanged;
  final String? title;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final d = details;
    Widget field(
      IconData icon,
      String label,
      String? value,
      VoidCallback onTap,
    ) => Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.indigo, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? 'Tap to choose',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: value == null
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );

    return SoftCard(
      shadowTint: AppColors.indigo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(title!, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
          ],
          if (showName) ...[
            TextFormField(
              initialValue: d.name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                prefixIcon: Icon(Icons.person_rounded),
              ),
              onChanged: (v) => onChanged(d.copyWith(name: v)),
            ),
            const SizedBox(height: 10),
          ],
          field(
            Icons.cake_rounded,
            'Date of birth',
            d.date == null ? null : DateFormat('d MMMM yyyy').format(d.date!),
            () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: d.date ?? DateTime(1995, 1, 1),
                firstDate: DateTime(1900),
                lastDate: DateTime.now(),
                initialEntryMode: DatePickerEntryMode.calendarOnly,
              );
              if (picked != null) onChanged(d.copyWith(date: picked));
            },
          ),
          const SizedBox(height: 10),
          field(
            Icons.schedule_rounded,
            'Time of birth',
            d.time?.format(context),
            () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: d.time ?? const TimeOfDay(hour: 6, minute: 0),
              );
              if (picked != null) onChanged(d.copyWith(time: picked));
            },
          ),
          const SizedBox(height: 10),
          field(Icons.place_rounded, 'Place of birth', d.place?.name, () async {
            final picked = await showModalBottomSheet<BirthPlace>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: AppColors.canvas,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              builder: (_) => const _PlacePicker(),
            );
            if (picked != null) onChanged(d.copyWith(place: picked));
          }),
        ],
      ),
    );
  }
}

/// Search places (Google Places via the backend), falling back to a list
/// of well-known cities.
class _PlacePicker extends ConsumerStatefulWidget {
  const _PlacePicker();

  @override
  ConsumerState<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends ConsumerState<_PlacePicker> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<(String, String, String)> _remote = const [];
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    setState(() {});
    _debounce?.cancel();
    if (v.trim().length < 3) {
      setState(() => _remote = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _searching = true);
      try {
        final r = await ref.read(contentRepositoryProvider).searchPlaces(v);
        if (mounted) setState(() => _remote = r);
      } catch (_) {
        if (mounted) setState(() => _remote = const []);
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  Future<void> _pickRemote((String, String, String) r) async {
    final (id, name, detail) = r;
    try {
      final place = await ref
          .read(contentRepositoryProvider)
          .placeDetails(id, detail.isEmpty ? name : '$name, $detail');
      if (mounted) Navigator.pop(context, place);
    } catch (e) {
      if (mounted) showSnack(context, 'Couldn’t load that place', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final local = _cities
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _q,
                autofocus: true,
                onChanged: _onChanged,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Search city or town of birth',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  for (final r in _remote)
                    ListTile(
                      leading: const Icon(
                        Icons.place_rounded,
                        color: AppColors.indigo,
                      ),
                      title: Text(r.$2),
                      subtitle: r.$3.isEmpty ? null : Text(r.$3),
                      onTap: () => _pickRemote(r),
                    ),
                  if (_remote.isNotEmpty) const Divider(),
                  if (local.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Text(
                        'Popular places',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  for (final c in local)
                    ListTile(
                      leading: const Icon(
                        Icons.location_city_rounded,
                        color: AppColors.saffronDark,
                      ),
                      title: Text(c.name),
                      onTap: () => Navigator.pop(context, c),
                    ),
                  if (local.isEmpty && _remote.isEmpty && !_searching)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No match. Try the nearest big city — for a birth '
                        'chart that is usually close enough.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KundaliResult extends StatelessWidget {
  const _KundaliResult({required this.details, required this.kundali});
  final BirthDetails details;
  final Kundali kundali;

  /// Traditional rule of thumb: Mars in the 1st, 2nd, 4th, 7th, 8th or 12th
  /// house from the Lagna.
  bool? get _mangalDosha {
    final lagna = Kundali.rashis.indexOf(kundali.ascendant);
    final mars = kundali.planets.where((p) => p.planet == 'Mars').firstOrNull;
    if (lagna < 0 || mars == null) return null;
    final idx = Kundali.rashis.indexOf(mars.rashi);
    if (idx < 0) return null;
    final house = (idx - lagna + 12) % 12 + 1;
    return const {1, 2, 4, 7, 8, 12}.contains(house);
  }

  @override
  Widget build(BuildContext context) {
    final k = kundali;
    final dosha = _mangalDosha;
    final facts = [
      (Icons.north_east_rounded, 'Lagna', k.ascendant, AppColors.saffron),
      (Icons.nightlight_round, 'Rashi (Moon)', k.moonSign, AppColors.indigo),
      (Icons.star_rounded, 'Nakshatra', k.nakshatra, AppColors.goldDark),
      if (k.sunSign.isNotEmpty)
        (Icons.wb_sunny_rounded, 'Sun sign', k.sunSign, AppColors.sindoor),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          decoration: BoxDecoration(
            gradient: AppColors.cosmicGradient,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            children: [
              Text(
                details.name.isEmpty ? 'Janma Kundali' : details.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${DateFormat('d MMM yyyy').format(details.date!)} · '
                '${details.time!.format(context)} · ${details.place!.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              AspectRatio(
                aspectRatio: 1,
                child: CustomPaint(
                  painter: _NorthChartPainter(
                    ascendant: Kundali.rashis.indexOf(k.ascendant),
                    planets: k.planets,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'North Indian chart · Lagna at the top centre',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ).enter(),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.7,
          children: [
            for (final (i, f) in facts.indexed)
              SoftCard(
                padding: const EdgeInsets.all(14),
                shadowTint: f.$4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Icon(f.$1, size: 16, color: f.$4),
                        const SizedBox(width: 6),
                        Text(
                          f.$2,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        f.$3.isEmpty ? '—' : f.$3,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (_rashiHindi[f.$3] != null)
                      Text(
                        _rashiHindi[f.$3]!,
                        style: TextStyle(fontSize: 12, color: f.$4),
                      ),
                  ],
                ),
              ).enter(index: i + 1),
          ],
        ),
        if (dosha != null || k.mangalDosha != null) ...[
          const SizedBox(height: 12),
          SoftCard(
            shadowTint: dosha == true ? AppColors.sindoor : AppColors.leaf,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBubble(
                  icon: dosha == true
                      ? Icons.local_fire_department_rounded
                      : Icons.verified_rounded,
                  color: dosha == true ? AppColors.sindoor : AppColors.leaf,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dosha == true
                            ? 'Mangal dosha indicated'
                            : 'No Mangal dosha',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        k.mangalDosha ??
                            (dosha == true
                                ? 'Mars sits in a house that traditionally '
                                      'gives Manglik dosha. An astrologer can '
                                      'check cancellations and remedies.'
                                : 'Mars is not placed in the houses linked '
                                      'with Manglik dosha.'),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).enter(index: 5),
        ],
        if (k.planets.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Graha positions',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final (i, p) in k.planets.indexed) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.indigo.withValues(
                            alpha: 0.1,
                          ),
                          child: Text(
                            _planetHindi[p.planet] ?? p.planet[0],
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.indigo,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            p.planet,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          p.rashi,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 54,
                          child: Text(
                            p.degree == 0
                                ? ''
                                : '${p.degree.toStringAsFixed(1)}°',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ).enter(index: 6),
        ],
        if (k.yogas.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Yogas', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final y in k.yogas)
                Pill(label: y, color: AppColors.goldDark),
            ],
          ),
        ],
        if (k.local)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Text(
              'Calculated with Swiss Ephemeris (Lahiri ayanamsa).',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
      ],
    );
  }
}

/// The square North Indian chart: houses are fixed, signs rotate so the
/// Lagna sits in the top-centre diamond.
class _NorthChartPainter extends CustomPainter {
  _NorthChartPainter({required this.ascendant, required this.planets});
  final int ascendant;
  final List<PlanetPosition> planets;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final line = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final rect = Rect.fromLTWH(0, 0, s, s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawRect(rect.deflate(1), line);
    canvas.drawLine(Offset.zero, Offset(s, s), line);
    canvas.drawLine(Offset(s, 0), Offset(0, s), line);
    canvas.drawPath(
      Path()
        ..moveTo(s / 2, 0)
        ..lineTo(s, s / 2)
        ..lineTo(s / 2, s)
        ..lineTo(0, s / 2)
        ..close(),
      line,
    );

    // Centre of each house, in house order 1..12 (counter-clockwise from
    // the top diamond).
    final centres = <Offset>[
      Offset(s * .5, s * .25),
      Offset(s * .25, s * .1),
      Offset(s * .1, s * .25),
      Offset(s * .25, s * .5),
      Offset(s * .1, s * .75),
      Offset(s * .25, s * .9),
      Offset(s * .5, s * .75),
      Offset(s * .75, s * .9),
      Offset(s * .9, s * .75),
      Offset(s * .75, s * .5),
      Offset(s * .9, s * .25),
      Offset(s * .75, s * .1),
    ];

    final byHouse = List.generate(12, (_) => <String>[]);
    if (ascendant >= 0) {
      for (final p in planets) {
        final idx = Kundali.rashis.indexOf(p.rashi);
        if (idx < 0) continue;
        byHouse[(idx - ascendant + 12) % 12].add(
          _planetHindi[p.planet] ?? p.planet.substring(0, 2),
        );
      }
    }

    for (var h = 0; h < 12; h++) {
      final c = centres[h];
      final big = h % 3 == 0; // kendra diamonds are larger
      final sign = ascendant < 0 ? null : (ascendant + h) % 12 + 1;
      if (sign != null) {
        _text(
          canvas,
          '$sign',
          c.translate(0, big ? -s * .085 : -s * .05),
          AppColors.cosmicAccent,
          s * .036,
          FontWeight.w700,
        );
      }
      final names = byHouse[h];
      if (h == 0) {
        _text(
          canvas,
          'Lagna',
          c.translate(0, s * .085),
          AppColors.gold,
          s * .03,
          FontWeight.w800,
        );
      }
      const perRow = 3;
      for (var i = 0; i < names.length; i++) {
        final row = i ~/ perRow;
        final inRow = math.min(perRow, names.length - row * perRow);
        final col = i % perRow;
        final dx = (col - (inRow - 1) / 2) * s * .07;
        _text(
          canvas,
          names[i],
          c.translate(dx, row * s * .045 - (big ? s * .015 : 0)),
          Colors.white,
          s * .038,
          FontWeight.w800,
        );
      }
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset centre,
    Color color,
    double size,
    FontWeight weight,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_NorthChartPainter old) =>
      old.ascendant != ascendant || old.planets != planets;
}

// ============================================================= matching

class _MatchingTab extends ConsumerStatefulWidget {
  const _MatchingTab();

  @override
  ConsumerState<_MatchingTab> createState() => _MatchingTabState();
}

class _MatchingTabState extends ConsumerState<_MatchingTab>
    with AutomaticKeepAliveClientMixin {
  BirthDetails _bride = const BirthDetails();
  BirthDetails _groom = const BirthDetails();
  Json? _result;
  bool _loading = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  Future<void> _match() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(contentRepositoryProvider)
          .matching(
            brideBirth: _bride.moment,
            bridePlace: _bride.place!,
            groomBirth: _groom.moment,
            groomPlace: _groom.place!,
          );
      if (mounted) setState(() => _result = r);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is StateError
              ? e.message
              : 'Kundali matching isn’t available right now. '
                    'Please try again later.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ready = _bride.complete && _groom.complete;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (_result != null) ...[
          _MatchResult(
            result: _result!,
            bride: _bride.name.isEmpty ? 'Bride' : _bride.name,
            groom: _groom.name.isEmpty ? 'Groom' : _groom.name,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => setState(() => _result = null),
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Change details'),
          ),
        ] else ...[
          const _CosmicIntro(
            title: 'Ashtakoota Guna Milan',
            body:
                'Compare two birth charts across the eight kootas — out of '
                '36 gunas — the way families traditionally do before a '
                'wedding.',
          ).enter(),
          const SizedBox(height: 16),
          _BirthForm(
            title: 'Bride',
            showName: true,
            details: _bride,
            onChanged: (d) => setState(() => _bride = d),
          ).enter(index: 1),
          const SizedBox(height: 14),
          _BirthForm(
            title: 'Groom',
            showName: true,
            details: _groom,
            onChanged: (d) => setState(() => _groom = d),
          ).enter(index: 2),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (_loading)
            const TempleLoader(size: 96, message: 'Matching the charts…')
          else
            GradientButton(
              label: 'Match kundalis',
              icon: Icons.favorite_rounded,
              gradient: AppColors.cosmicGradient,
              onPressed: ready ? _match : null,
            ),
        ],
      ],
    );
  }
}

class _MatchResult extends StatelessWidget {
  const _MatchResult({
    required this.result,
    required this.bride,
    required this.groom,
  });
  final Json result;
  final String bride;
  final String groom;

  @override
  Widget build(BuildContext context) {
    final data = result['data'] is Map ? asJson(result['data']) : result;
    final milan = asJson(data['guna_milan']);
    final total = dbl(milan['total_points'] ?? data['total_points']);
    final max = dbl(milan['maximum_points'], 36);
    final kootas = asJsonList(milan['guna'] ?? data['aspects']);
    final message = asJson(data['message']);
    final pct = max == 0 ? 0.0 : (total / max).clamp(0.0, 1.0);
    final verdict = total >= 28
        ? ('Excellent match', AppColors.leaf)
        : total >= 18
        ? ('Good match', AppColors.goldDark)
        : ('Needs guidance', AppColors.sindoor);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: AppColors.cosmicGradient,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            children: [
              Text(
                '$bride  ♥  $groom',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox.square(
                dimension: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: pct),
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => CircularProgressIndicator(
                          value: v,
                          strokeWidth: 12,
                          strokeCap: StrokeCap.round,
                          backgroundColor: Colors.white12,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          total.toStringAsFixed(total % 1 == 0 ? 0 : 1),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'of ${max.toStringAsFixed(0)} gunas',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Pill(label: verdict.$1, color: verdict.$2, filled: true),
              if (str(message['description']).isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  str(message['description']),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, height: 1.4),
                ),
              ],
            ],
          ),
        ).enter(),
        if (kootas.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'The eight kootas',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          for (final (i, g) in kootas.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            str(g['name']),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          '${dbl(g['obtained_points'] ?? g['points']).toStringAsFixed(1)} / '
                          '${dbl(g['maximum_points'] ?? g['max']).toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.indigo,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        minHeight: 6,
                        value: dbl(g['maximum_points'] ?? g['max']) == 0
                            ? 0
                            : dbl(g['obtained_points'] ?? g['points']) /
                                  dbl(g['maximum_points'] ?? g['max']),
                        color: AppColors.indigo,
                        backgroundColor: AppColors.indigo.withValues(
                          alpha: 0.1,
                        ),
                      ),
                    ),
                    if (str(g['description']).isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        str(g['description']),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ).enter(index: i + 1),
            ),
        ],
      ],
    );
  }
}
