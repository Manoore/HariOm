import 'package:intl/intl.dart';

final _rupee = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);
final _rupeePrecise = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

String rupees(num? amount) {
  final v = amount ?? 0;
  return v % 1 == 0 ? _rupee.format(v) : _rupeePrecise.format(v);
}

String shortDate(DateTime? d) =>
    d == null ? '—' : DateFormat('d MMM yyyy').format(d);

String dateTime(DateTime? d) =>
    d == null ? '—' : DateFormat('d MMM yyyy, h:mm a').format(d);

String apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String titleCase(String s) => s
    .replaceAll('_', ' ')
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// "just now", "5 min ago", "3 h ago", "2 d ago", then a short date.
String timeAgo(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  return shortDate(d);
}
