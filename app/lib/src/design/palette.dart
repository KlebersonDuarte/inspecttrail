import 'package:material_ui/material_ui.dart';

class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.wall,
    required this.wallShade,
    required this.sheet,
    required this.structure,
    required this.onStructure,
    required this.action,
    required this.onAction,
    required this.ink,
    required this.softInk,
    required this.line,
    required this.stamp,
    required this.pass,
    required this.shadow,
  });

  static const tag = Color(0xFFFFC93C);
  static const tagInk = Color(0xFF0A2328);
  static const idleTag = Color(0xFFC3D0CE);

  /// Red and green dark enough to read on every tag.
  static const tagStamp = Color(0xFF8E1A0C);
  static const tagPass = Color(0xFF0A4F3C);
  static const metal = Color(0xFF9FB3B2);

  static const tapes = [
    Color(0xFF1F5FD0),
    Color(0xFFBF5008),
    Color(0xFF277E45),
    Color(0xFF7446B8),
    Color(0xFFC8336B),
    Color(0xFF187695),
  ];

  static const light = Palette(
    wall: Color(0xFFDDE6E4),
    wallShade: Color(0xFFCCD8D6),
    sheet: Color(0xFFF8FBFA),
    structure: Color(0xFF0C3B42),
    onStructure: Color(0xFFE8F1EF),
    action: Color(0xFF0C3B42),
    onAction: Color(0xFFFFFFFF),
    ink: Color(0xFF0A2328),
    softInk: Color(0xFF44605F),
    line: Color(0xFFAFC1BF),
    stamp: Color(0xFFBF2C1B),
    pass: Color(0xFF12745A),
    shadow: Color(0x380A2328),
  );

  static const dark = Palette(
    wall: Color(0xFF12292E),
    wallShade: Color(0xFF18343A),
    sheet: Color(0xFF1D3D43),
    structure: Color(0xFF07191D),
    onStructure: Color(0xFFE1EDEA),
    action: tag,
    onAction: tagInk,
    ink: Color(0xFFE9F2F0),
    softInk: Color(0xFFA9C0BE),
    line: Color(0xFF44666A),
    stamp: Color(0xFFFF8A76),
    pass: Color(0xFF5FD3AC),
    shadow: Color(0x66000000),
  );

  final Color wall;
  final Color wallShade;
  final Color sheet;
  final Color structure;
  final Color onStructure;
  final Color action;
  final Color onAction;
  final Color ink;
  final Color softInk;
  final Color line;
  final Color stamp;
  final Color pass;
  final Color shadow;

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
