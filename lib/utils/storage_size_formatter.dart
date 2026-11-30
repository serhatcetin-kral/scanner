import 'package:intl/intl.dart';

/// Formats logical byte counts using decimal units and the selected locale.
String formatStorageSize(int bytes, String locale) {
  if (bytes < 1000) {
    return '${NumberFormat.decimalPattern(locale).format(bytes)} B';
  }
  final (divisor, unit) = bytes >= 1000000000
      ? (1000000000, 'GB')
      : bytes >= 1000000
          ? (1000000, 'MB')
          : (1000, 'KB');
  final formatted = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 1,
  ).format(bytes / divisor);
  return '$formatted $unit';
}
