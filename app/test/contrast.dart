import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Compares the color of every visible text with the background that was
/// really painted behind it.
Future<void> expectReadable(WidgetTester tester, String screen) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  final ratio = tester.view.devicePixelRatio;
  final area = Offset.zero & view.size;
  final pixels = (await tester.runAsync(() async {
    final image = await layer.toImage(area, pixelRatio: 1 / ratio);
    final bytes = (await image.toByteData())!;
    image.dispose();
    return bytes;
  }))!;

  /// Read around the text, because thick letters can cover most of the box.
  Color? behind(Rect box) {
    final counts = <int, int>{};
    void count(double x, double y) {
      if (!area.contains(Offset(x, y))) return;
      final position = y.floor() * area.width.toInt() + x.floor();
      final color = pixels.getUint32(position * 4);
      counts[color] = (counts[color] ?? 0) + 1;
    }

    final edge = box.inflate(2);
    for (var x = edge.left; x < edge.right; x++) {
      count(x, edge.top);
      count(x, edge.bottom);
    }
    for (var y = edge.top; y < edge.bottom; y++) {
      count(edge.left, y);
      count(edge.right, y);
    }
    if (counts.isEmpty) return null;
    final rgba = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return Color(0xFF000000 | rgba.key >> 8);
  }

  final problems = <String>{};
  for (final element in find.byType(RichText).hitTestable().evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final box = MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      Offset.zero & paragraph.size,
    ).intersect(area);
    if (box.isEmpty || _isDisabled(element)) continue;
    final background = behind(box);
    if (background == null) continue;
    paragraph.text.visitChildren((span) {
      final text = span is TextSpan ? span.text?.trim() ?? '' : '';
      final style = span.style ?? paragraph.text.style;
      final color = style?.color ?? paragraph.text.style?.color;
      if (text.isEmpty || color == null) return true;
      final size = style?.fontSize ?? 14;
      final contrast = _contrast(
        Color.alphaBlend(color, background),
        background,
      );
      if (contrast < (size >= 24 ? 3 : 4.5)) {
        problems.add('"$text" ${contrast.toStringAsFixed(2)}');
      }
      return true;
    });
  }
  expect(problems, isEmpty, reason: screen);
}

/// Stops along the way, because the background may change behind the text.
Future<void> expectReadableWhileScrolling(
  WidgetTester tester,
  String screen,
) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  for (var offset = 0.0; ; offset += 45) {
    position.jumpTo(min(offset, position.maxScrollExtent));
    await tester.pump();
    await expectReadable(tester, '$screen at ${position.pixels.round()}');
    if (offset >= position.maxScrollExtent) return;
  }
}

bool _isDisabled(Element element) {
  var disabled = false;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is ButtonStyleButton) disabled = !widget.enabled;
    return !disabled && widget is! ButtonStyleButton;
  });
  return disabled;
}

double _contrast(Color a, Color b) {
  final (first, second) = (a.computeLuminance(), b.computeLuminance());
  return (max(first, second) + 0.05) / (min(first, second) + 0.05);
}
