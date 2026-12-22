import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';

abstract final class LetterWidth {
  static const condensed = 66.0;
  static const normal = 100.0;
  static const wide = 118.0;
}

TextStyle archivo(
  double size, {
  int weight = 450,
  double width = LetterWidth.normal,
  double height = 1.4,
  Color? color,
}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  height: height,
  color: color,
  fontVariations: [
    FontVariation('wght', weight.toDouble()),
    FontVariation('wdth', width),
  ],
);

ThemeData inspectTrailTheme(Brightness brightness) {
  final palette = brightness == Brightness.light ? Palette.light : Palette.dark;
  final title = archivo(
    17,
    weight: 720,
    width: LetterWidth.wide,
    height: 1.2,
    color: palette.ink,
  );
  final button = archivo(15, weight: 650, height: 1.2);
  const cutCorners = BeveledRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(7)),
  );
  const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 16);

  UnderlineInputBorder underline(Color color, double width) =>
      UnderlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: color, width: width),
      );

  WidgetStateBorderSide focusRing(Color color, {BorderSide? idle}) =>
      WidgetStateBorderSide.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: color, width: 3)
            : idle,
      );

  return ThemeData(
    brightness: brightness,
    fontFamily: 'Archivo',
    splashFactory: InkRipple.splashFactory,
    extensions: [palette],
    scaffoldBackgroundColor: palette.wall,
    focusColor: palette.ink.withValues(alpha: 0.22),
    dividerTheme: DividerThemeData(color: palette.line, space: 1, thickness: 1),
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: palette.structure,
          brightness: brightness,
        ).copyWith(
          primary: palette.action,
          onPrimary: palette.onAction,
          surface: palette.sheet,
          onSurface: palette.ink,
          onSurfaceVariant: palette.softInk,
          outline: palette.line,
          error: palette.stamp,
        ),
    textTheme: TextTheme(
      displaySmall: archivo(
        38,
        weight: 800,
        width: LetterWidth.wide,
        height: 1.05,
        color: palette.ink,
      ),
      headlineSmall: archivo(
        25,
        weight: 760,
        width: LetterWidth.wide,
        height: 1.15,
        color: palette.ink,
      ),
      titleMedium: title,
      titleLarge: title.copyWith(fontSize: 21),
      bodyLarge: archivo(16, color: palette.ink),
      bodyMedium: archivo(14.5, color: palette.ink),
      bodySmall: archivo(13, color: palette.softInk),
      labelLarge: button,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            shape: cutCorners,
            padding: buttonPadding,
            textStyle: button,
          ).copyWith(
            foregroundBuilder: sinkingLabel,
            side: focusRing(
              brightness == Brightness.light ? Palette.tag : Palette.tagInk,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            shape: cutCorners,
            padding: buttonPadding,
            textStyle: button,
            foregroundColor: palette.ink,
          ).copyWith(
            foregroundBuilder: sinkingLabel,
            side: focusRing(
              palette.ink,
              idle: BorderSide(color: palette.ink, width: 1.4),
            ),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: cutCorners,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        textStyle: button,
        foregroundColor: palette.ink,
      ).copyWith(foregroundBuilder: sinkingLabel, side: focusRing(palette.ink)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(side: focusRing(palette.ink)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.wall.withValues(alpha: 0.55),
      labelStyle: archivo(15, color: palette.softInk),
      floatingLabelStyle: archivo(15, weight: 600, color: palette.ink),
      errorStyle: archivo(13, weight: 550, color: palette.stamp),
      errorMaxLines: 3,
      enabledBorder: underline(palette.ink, 1.4),
      disabledBorder: underline(palette.line, 1.4),
      focusedBorder: underline(palette.ink, 3),
      errorBorder: underline(palette.stamp, 1.4),
      focusedErrorBorder: underline(palette.stamp, 3),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: cutCorners,
      backgroundColor: Palette.tagInk,
      contentTextStyle: archivo(14.5, color: Colors.white),
      actionTextColor: Palette.tag,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: const BoxDecoration(color: Palette.tagInk),
      textStyle: archivo(13, color: Colors.white),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.sheet,
      shape: const BeveledRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      titleTextStyle: title.copyWith(fontSize: 21),
      contentTextStyle: archivo(15, color: palette.ink),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.ink),
  );
}

/// A notice keeps its distance from the edges of a narrow screen.
ThemeData withNoticeWidth(ThemeData theme, double screenWidth) =>
    theme.copyWith(
      snackBarTheme: theme.snackBarTheme.copyWith(
        width: min(460, screenWidth - 32),
      ),
    );

/// Controls printed on a tag keep the same ink in light and dark mode.
final onTagTheme = _onTag(inspectTrailTheme(Brightness.light));

ThemeData _onTag(ThemeData base) {
  const disabledInk = Color(0xFF4F5A3E);
  return base.copyWith(
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: const Color(0x59FFFFFF),
      labelStyle: archivo(15, color: const Color(0xFF3B4A34)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style!.copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? const Color(0x330A2328)
              : Palette.tagInk,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? disabledInk
              : Colors.white,
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? const BorderSide(color: Colors.white, width: 3)
              : null,
        ),
      ),
    ),
  );
}
