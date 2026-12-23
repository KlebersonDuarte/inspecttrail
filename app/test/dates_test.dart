import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/dates.dart';

void main() {
  test('a date of another year shows its year', () {
    final today = DateTime(2026, 12, 31);
    expect(shortDate(today, DateTime(2026, 12, 30)), '30 Dec');
    expect(shortDate(today, DateTime(2027)), '1 Jan 2027');
    expect(shortDate(today, DateTime(2025, 12, 30)), '30 Dec 2025');
    expect(clockTime(today, DateTime(2025, 12, 30, 9)), contains('2025'));
  });
}
