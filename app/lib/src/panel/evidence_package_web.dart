import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

@JS('Intl.DateTimeFormat')
extension type _DateFormat._(JSObject _) implements JSObject {
  external factory _DateFormat();
  external _DateOptions resolvedOptions();
}

extension type _DateOptions._(JSObject _) implements JSObject {
  external String? get timeZone;
}

String? localTimeZone() => _DateFormat().resolvedOptions().timeZone;

bool saveFile(String name, String type, Uint8List content) {
  final url = web.URL.createObjectURL(
    web.Blob([content.toJS].toJS, web.BlobPropertyBag(type: type)),
  );
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(link);
  link
    ..click()
    ..remove();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}

void openVerifier() => web.window.open('/verify/', '_blank', 'noopener');
