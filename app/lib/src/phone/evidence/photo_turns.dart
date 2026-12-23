import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = EventChannel('dev.klebersonduarte.inspecttrail/photo_turns');

/// How many quarter turns to the right bring a photo upright, for the way the
/// phone is held now.
final photoTurnsProvider = StreamProvider.autoDispose<int>(
  (ref) => _channel.receiveBroadcastStream().cast<int>(),
);
