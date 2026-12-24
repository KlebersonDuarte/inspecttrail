import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/design/motion.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  if (find.byType(SettlingDialog).evaluate().isNotEmpty) {
    await tester.pump(SettlingDialog.length);
  }
}
