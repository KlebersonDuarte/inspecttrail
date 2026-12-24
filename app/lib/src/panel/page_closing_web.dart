import 'dart:js_interop';

import 'package:web/web.dart' as web;

final JSFunction _ask = ((web.Event event) => event.preventDefault()).toJS;

/// The browser writes the question itself.
void askBeforeClosing({required bool ask}) => ask
    ? web.window.addEventListener('beforeunload', _ask)
    : web.window.removeEventListener('beforeunload', _ask);
