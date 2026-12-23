import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

bool saveFile(String name, Uint8List content) {
  final url = web.URL.createObjectURL(
    web.Blob([content.toJS].toJS, web.BlobPropertyBag(type: 'application/zip')),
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
