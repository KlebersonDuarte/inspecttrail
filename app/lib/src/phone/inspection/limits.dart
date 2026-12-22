import '../store/phone_database.dart';

String formatReading(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toString();

String? limitsOf(ChecklistItem item) {
  final unit = item.unit == null ? '' : ' ${item.unit}';
  return switch ((item.minimum, item.maximum)) {
    (final minimum?, final maximum?) =>
      'From ${formatReading(minimum)} to ${formatReading(maximum)}$unit',
    (final minimum?, null) => 'At least ${formatReading(minimum)}$unit',
    (null, final maximum?) => 'At most ${formatReading(maximum)}$unit',
    _ => null,
  };
}
