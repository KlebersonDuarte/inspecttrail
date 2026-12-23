import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final todayProvider = NotifierProvider<TodayController, DateTime>(
  TodayController.new,
);

/// Follows the clock, because a screen can stay open for days.
class TodayController extends Notifier<DateTime> {
  @override
  DateTime build() {
    final timer = Timer.periodic(const Duration(minutes: 1), (_) => _follow());
    final lifecycle = AppLifecycleListener(onShow: _follow);
    ref
      ..onDispose(timer.cancel)
      ..onDispose(lifecycle.dispose);
    return _read();
  }

  void _follow() => state = _read();

  DateTime _read() => DateUtils.dateOnly(ref.read(clockProvider)());
}
