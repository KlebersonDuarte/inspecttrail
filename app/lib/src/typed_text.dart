import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

final _control = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F-\x9F]');

/// Removes what a keyboard never types but a paste can bring, and that the
/// server refuses.
String readable(String text) =>
    utf8.decode(utf8.encode(text.replaceAll(_control, '')));

/// Counts like the server does, where one emoji can take many positions.
class TextLimit extends TextInputFormatter {
  const TextLimit(this.maximum);

  final int maximum;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.composing.isValid && newValue.text.length <= maximum) {
      return newValue;
    }
    var text = readable(newValue.text);
    if (text.length > maximum) {
      final kept = StringBuffer();
      for (final character in text.characters) {
        if (kept.length + character.length > maximum) break;
        kept.write(character);
      }
      text = kept.toString();
    }
    return text == newValue.text
        ? newValue
        : TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(
              offset: newValue.selection.end.clamp(0, text.length),
            ),
          );
  }
}
