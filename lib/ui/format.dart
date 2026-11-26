import 'package:intl/intl.dart';

final _cache = <int, NumberFormat>{};

/// Spanish (Chile) number formatting: decimal comma, no grouping for small values.
String fmt(num v, [int decimals = 1]) {
  final f = _cache.putIfAbsent(decimals, () => NumberFormat.decimalPatternDigits(locale: 'es_CL', decimalDigits: decimals));
  return f.format(v);
}

String signed(num v, [int decimals = 1]) =>
    '${v > 0
        ? '+'
        : v < 0
        ? '−'
        : '±'}${fmt(v.abs(), decimals)}';

final _day = DateFormat("d MMM", 'es');
final _time = DateFormat('HH:mm', 'es');
final _weekday = DateFormat("EEEE d MMM", 'es');

String dayMonth(DateTime d) => _day.format(d).replaceAll('.', '');
String clock(DateTime d) => _time.format(d);
String longDay(DateTime d) {
  final s = _weekday.format(d).replaceAll('.', '');
  return s[0].toUpperCase() + s.substring(1);
}

/// Difference between two values after rounding each to [decimals], so the
/// shown change always matches the shown values (78,0 → 76,8 is −1,2).
double roundedDiff(num b, num a, [int decimals = 1]) {
  final k = [1, 10, 100, 1000][decimals];
  return ((b * k).round() - (a * k).round()) / k;
}
