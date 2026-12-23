import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';
import 'package:inspecttrail/src/phone/evidence/photo_preparation.dart';
import 'package:inspecttrail/src/phone/evidence/signature_pad.dart';

void main() {
  /// The segments before the picture, by their marker.
  Set<int> markersOf(Uint8List jpeg) {
    expect(jpeg.sublist(0, 2), [0xFF, 0xD8]);
    expect(jpeg.sublist(jpeg.length - 2), [0xFF, 0xD9]);
    final markers = <int>{};
    var at = 2;
    while (jpeg[at + 1] != 0xDA) {
      expect(jpeg[at], 0xFF);
      markers.add(jpeg[at + 1]);
      at += 2 + (jpeg[at + 2] << 8 | jpeg[at + 3]);
    }
    return markers;
  }

  test('a photo becomes upright, smaller and without hidden data', () {
    final original = Image(width: 2000, height: 1000);
    fill(original, color: ColorRgb8(20, 60, 200));
    fillRect(
      original,
      x1: 0,
      y1: 0,
      x2: 999,
      y2: 999,
      color: ColorRgb8(220, 30, 20),
    );
    original.exif.imageIfd.orientation = 6;
    original.exif.imageIfd['Make'] = IfdValueAscii('Some phone');
    original.exif.gpsIfd['GPSLatitudeRef'] = IfdValueAscii('S');
    final taken = encodeJpg(original);
    expect(markersOf(taken), contains(0xE1));

    final drawn = redrawPhoto(taken, 0);

    expect(markersOf(drawn).difference({0xE0, 0xDB, 0xC0, 0xC4}), isEmpty);
    final photo = decodeJpg(drawn)!;
    expect((photo.width, photo.height), (800, 1600));
    expect(photo.getPixel(400, 200).r, greaterThan(150));
    expect(photo.getPixel(400, 1400).b, greaterThan(150));
  });

  test('a photo of a phone lying down is turned upright', () {
    final original = Image(width: 400, height: 800);
    fill(original, color: ColorRgb8(20, 60, 200));
    fillRect(
      original,
      x1: 200,
      y1: 0,
      x2: 399,
      y2: 799,
      color: ColorRgb8(220, 30, 20),
    );
    final taken = encodeJpg(original);

    final rightSideUp = decodeJpg(redrawPhoto(taken, 3))!;
    expect((rightSideUp.width, rightSideUp.height), (800, 400));
    expect(rightSideUp.getPixel(400, 50).r, greaterThan(150));
    expect(rightSideUp.getPixel(400, 350).b, greaterThan(150));

    final leftSideUp = decodeJpg(redrawPhoto(taken, 1))!;
    expect((leftSideUp.width, leftSideUp.height), (800, 400));
    expect(leftSideUp.getPixel(400, 50).b, greaterThan(150));
    expect(leftSideUp.getPixel(400, 350).r, greaterThan(150));
  });

  test('a photo with too much detail still fits', () {
    final random = Random(1);
    final noise = Image(width: 1600, height: 1200);
    for (final pixel in noise) {
      pixel.setRgb(
        random.nextInt(256),
        random.nextInt(256),
        random.nextInt(256),
      );
    }
    expect(
      redrawPhoto(encodeJpg(noise, quality: 95), 0).length,
      lessThanOrEqualTo(largestPhoto),
    );
  });

  test('something that is not a photo is refused', () {
    expect(() => redrawPhoto(Uint8List(0), 0), throwsA(anything));
    expect(
      () => redrawPhoto(Uint8List.fromList([1, 2, 3]), 0),
      throwsA(anything),
    );
  });

  testWidgets('a signature is saved as a picture without hidden data', (
    tester,
  ) async {
    final drawing = SignatureDrawing()..begin(const Offset(0.1, 0.2));
    expect(drawing.isEnough, isFalse);
    drawing.extend(const Offset(9, 9));
    expect(drawing.isEnough, isTrue);

    final png = (await tester.runAsync(drawing.toPng))!;
    final chunks = <String>{};
    for (var at = 8; at < png.length;) {
      final size = ByteData.sublistView(png, at, at + 4).getUint32(0);
      chunks.add(String.fromCharCodes(png, at + 4, at + 8));
      at += 12 + size;
    }
    expect(
      chunks.difference({
        'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'gAMA', 'cHRM', 'sRGB', //
        'iCCP', 'cICP', 'sBIT', 'pHYs',
      }),
      isEmpty,
    );
    final picture = decodePng(png)!;
    expect((picture.width, picture.height), (1000, 500));
    expect(picture.getPixel(5, 5).r, 255);
    expect(picture.getPixel(550, 350).r, lessThan(120));
  });
}
