/// Tolerant JSON readers. The backend is MongoDB-backed and fields are often
/// missing, null, or typed loosely (ints vs doubles), so models read through
/// these helpers instead of hard casts.
typedef Json = Map<String, dynamic>;

Json asJson(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return <String, dynamic>{};
}

List<Json> asJsonList(Object? v) {
  if (v is List) return v.map(asJson).toList();
  return const [];
}

String str(Object? v, [String fallback = '']) {
  if (v == null) return fallback;
  if (v is String) return v;
  return v.toString();
}

String? strOrNull(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

double dbl(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

int integer(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

bool boolean(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is String) return v.toLowerCase() == 'true';
  if (v is num) return v != 0;
  return fallback;
}

DateTime? date(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  var s = v.toString().trim();
  // The backend stores UTC but often serialises it without a zone
  // ("2026-12-04T05:42:34.268"); Dart would read that as local time.
  // Date-only values ("2026-12-04") stay local calendar dates.
  if (s.contains('T') && !_hasZone.hasMatch(s)) s = '${s}Z';
  return DateTime.tryParse(s)?.toLocal();
}

/// For values the app itself sent as local wall-clock time without a zone
/// (e.g. `booking_date`): read them back as local, not UTC.
DateTime? localDate(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString());
}

final _hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false);

List<String> strList(Object? v) {
  if (v is List) return v.map((e) => e.toString()).toList();
  return const [];
}

/// Reads a field that may be either a plain string or an object with a
/// `name` key (e.g. Panchang `tithi`).
String nameOf(Object? v) {
  if (v is Map) return str(v['name'] ?? v['en'] ?? v.values.firstOrNull);
  return str(v);
}
