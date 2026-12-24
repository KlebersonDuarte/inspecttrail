import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/environment.dart';

void main() {
  for (final address in [
    'https://inspections.example.com',
    'http://127.0.0.1:5080',
    'http://localhost:5080',
  ]) {
    test('$address is accepted', () {
      Environment.requireProtection(Uri.parse(address));
    });
  }

  for (final address in [
    'http://inspections.example.com',
    'http://192.168.0.10:5080',
    'http://127.0.0.1.example.com',
    'ftp://127.0.0.1',
    '127.0.0.1:5080',
  ]) {
    test('$address is refused', () {
      expect(
        () => Environment.requireProtection(Uri.parse(address)),
        throwsA(anything),
      );
    });
  }
}
