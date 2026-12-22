import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Prints from a hidden frame, so no pop-up needs permission.
Future<bool> printLabel(String svg) async {
  final url = web.URL.createObjectURL(
    web.Blob([svg.toJS].toJS, web.BlobPropertyBag(type: 'image/svg+xml')),
  );
  final frame = web.HTMLIFrameElement()
    ..style.position = 'fixed'
    ..style.width = '0'
    ..style.height = '0'
    ..style.border = '0';
  final loaded = Completer<void>();
  frame.onload = ((web.Event _) {
    if (!loaded.isCompleted) loaded.complete();
  }).toJS;
  frame.src = url;
  web.document.body!.append(frame);
  await loaded.future.timeout(const Duration(seconds: 10), onTimeout: () {});

  final window = frame.contentWindow;
  if (window == null) return false;
  window
    ..focus()
    ..print();
  Timer(const Duration(minutes: 1), () {
    frame.remove();
    web.URL.revokeObjectURL(url);
  });
  return true;
}
