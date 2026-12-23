import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart';

final photoPreparationProvider =
    Provider<Future<Uint8List> Function(Uint8List original, int turns)>(
      (ref) =>
          (original, turns) => Isolate.run(() => redrawPhoto(original, turns)),
    );

/// Small enough for forty photos in one inspection.
const largestPhoto = 900 * 1000;

const _attempts = [(1600, 82), (1600, 60), (1200, 60), (800, 50)];

/// Draws the photo again, upright and without the hidden data of the camera,
/// such as the location. [turns] are quarter turns to the right.
Uint8List redrawPhoto(Uint8List original, int turns) {
  final taken = bakeOrientation(decodeJpg(original)!);
  final photo = turns == 0 ? taken : copyRotate(taken, angle: turns * 90);
  late Uint8List drawn;
  for (final (side, quality) in _attempts) {
    drawn = encodeJpg(_plain(_fit(photo, side)), quality: quality);
    if (drawn.length <= largestPhoto) break;
  }
  return drawn;
}

Image _fit(Image photo, int side) {
  if (photo.width <= side && photo.height <= side) return photo;
  return photo.width >= photo.height
      ? copyResize(photo, width: side, interpolation: Interpolation.average)
      : copyResize(photo, height: side, interpolation: Interpolation.average);
}

Image _plain(Image photo) => photo
  ..exif = ExifData()
  ..iccProfile = null
  ..textData = null;
