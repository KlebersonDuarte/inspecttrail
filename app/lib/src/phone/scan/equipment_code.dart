final _printed = RegExp(r'^EQ-\d{6,9}$');
final _digits = RegExp(r'^\d{1,9}$');

/// Reads what a tag says, or the number typed from it.
String? equipmentCode(String text) {
  final code = text.trim().toUpperCase();
  if (_printed.hasMatch(code)) return code;
  return _digits.hasMatch(code) ? 'EQ-${code.padLeft(6, '0')}' : null;
}
