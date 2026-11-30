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
