// BondiUY theme: elegant white (and graphite in dark), sheets with a subtle
// gradient over the map, system typography with tabular figures.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../map/map_style.dart';
import 'look.dart';
import 'sky.dart';

/// Semantic colors of the app, in light and dark.
@immutable
class BondiColors extends ThemeExtension<BondiColors> {
  final Brightness brightness;

  /// Sheet fill (panels, cards, sheets): opaque, with a barely perceptible
  /// gradient (lighter at the top). And the solid color for flat backgrounds
  /// (dialogs, full screens).
  final Color sheetAbove;
  final Color sheetBelow;
  final Color sheetSolid;

  /// Sheet edge: catches the light at the top, settles at the bottom.
  final Color borderLight;
  final Color borderShadow;

  /// Long diffuse shadow + contact shadow.
  final Color shadow;
  final Color shadowNear;

  /// Layer on top of the sheet (rows, inner tiles).
  final Color layer;
  final Color layerBorder;

  final Color text;
  final Color textSoft;
  final Color textFaint;
  final Color separator;
  final Color surface; // chips, rows, fields

  /// Primary action (button "Empezar viaje"): ink on white / white on graphite.
  final Color action;
  final Color overAction;

  final Color walk;
  final Color bus;
  final Color live;

  /// "Per schedule": an estimate, not a reading. Slate, quiet, with a clock
  /// icon and the word; never amber, which means "careful".
  final Color scheduled;

  /// "Careful": a long walk, a bus you may not catch. The only use of amber.
  final Color alert;
  final Color alertTint;
  final Color danger;

  /// What an option costs ("pero llegás 6 min más tarde"): it must not hide
  /// in grey, and it is not a warning either, so neither amber nor the
  /// line's red. Each style has its own; the skies take Rambla's.
  final Color cost;

  final MapStyle map;

  const BondiColors({
    required this.brightness,
    required this.sheetAbove,
    required this.sheetBelow,
    required this.sheetSolid,
    required this.borderLight,
    required this.borderShadow,
    required this.shadow,
    required this.shadowNear,
    required this.layer,
    required this.layerBorder,
    required this.text,
    required this.textSoft,
    required this.textFaint,
    required this.separator,
    required this.surface,
    required this.action,
    required this.overAction,
    required this.walk,
    required this.bus,
    required this.live,
    required this.scheduled,
    required this.alert,
    required this.alertTint,
    required this.danger,
    required this.cost,
    required this.map,
  });

  static const light = BondiColors(
    brightness: Brightness.light,
    sheetAbove: Color(0xFFFFFFFF),
    sheetBelow: Color(0xFFF4F6F9),
    sheetSolid: Color(0xFFFFFFFF),
    borderLight: Color(0xFFFFFFFF),
    borderShadow: Color(0x17101828),
    shadow: Color(0x2E1A2433),
    shadowNear: Color(0x14000000),
    layer: Color(0xFFF1F3F7),
    layerBorder: Color(0x0F101828),
    text: Color(0xFF111318),
    textSoft: Color(0xFF5C616C),
    textFaint: Color(0xFF8A8F99),
    separator: Color(0x14111318),
    surface: Color(0x0D111318),
    action: Color(0xFF111318),
    overAction: Color(0xFFFFFFFF),
    walk: Color(0xFF2563EB),
    bus: Color(0xFFE0412F),
    live: Color(0xFF0B8A5C),
    scheduled: Color(0xFF5A6B82),
    alert: Color(0xFFA55A00),
    alertTint: Color(0xFFFFF1DC),
    danger: Color(0xFFC62828),
    cost: Color(0xFFA62D5C),
    map: MapStyle.light,
  );

  static const dark = BondiColors(
    brightness: Brightness.dark,
    sheetAbove: Color(0xFF2B2F38),
    sheetBelow: Color(0xFF1E2128),
    sheetSolid: Color(0xFF1C1F26),
    borderLight: Color(0x33FFFFFF),
    borderShadow: Color(0x0AFFFFFF),
    shadow: Color(0x80000000),
    shadowNear: Color(0x40000000),
    layer: Color(0xFF343944),
    layerBorder: Color(0x12FFFFFF),
    text: Color(0xFFF2F4F7),
    textSoft: Color(0xFFA7AEBA),
    textFaint: Color(0xFF7A818D),
    separator: Color(0x14FFFFFF),
    surface: Color(0x12FFFFFF),
    action: Color(0xFFF2F4F7),
    overAction: Color(0xFF111318),
    walk: Color(0xFF6B9BFF),
    bus: Color(0xFFFF6A55),
    live: Color(0xFF36D08F),
    scheduled: Color(0xFFA3B0C2),
    alert: Color(0xFFF2A93B),
    alertTint: Color(0xFF3B3022),
    danger: Color(0xFFFF6B6B),
    cost: Color(0xFFF28DB2),
    map: MapStyle.dark,
  );

  /// Boleto: cream paper with grain, navy ink for the text and the action,
  /// red ink for the bus, a green stamp for "live", ochre for "careful".
  static const boletoLight = BondiColors(
    brightness: Brightness.light,
    sheetAbove: Color(0xFFFBF6EA),
    sheetBelow: Color(0xFFF5EDDB),
    sheetSolid: Color(0xFFF8F1E2),
    // The printed rule inside the edge, and the cut edge itself.
    borderLight: Color(0x421F2533),
    borderShadow: Color(0x241F2533),
    // Paper resting on paper: short and close.
    shadow: Color(0x3346351A),
    shadowNear: Color(0x4D3B2C12),
    layer: Color(0xFFF0E6D1),
    layerBorder: Color(0x2E1F2533),
    text: Color(0xFF1F2533),
    textSoft: Color(0xFF575663),
    textFaint: Color(0xFF8A8372),
    separator: Color(0x331F2533),
    surface: Color(0x121F2533),
    action: Color(0xFF22305A),
    overAction: Color(0xFFFBF6EA),
    walk: Color(0xFF24489A),
    bus: Color(0xFFC8372D),
    live: Color(0xFF2D7A4B),
    scheduled: Color(0xFF6A6876),
    alert: Color(0xFF9A5A12),
    alertTint: Color(0xFFF4E1BC),
    danger: Color(0xFFB3261E),
    cost: Color(0xFF8A2C4C),
    map: MapStyle.boletoLight,
  );

  /// Boleto at night: navy paper, cream ink.
  static const boletoDark = BondiColors(
    brightness: Brightness.dark,
    sheetAbove: Color(0xFF242B3D),
    sheetBelow: Color(0xFF1D2333),
    sheetSolid: Color(0xFF1E2434),
    borderLight: Color(0x4DEDE4CF),
    borderShadow: Color(0x26EDE4CF),
    shadow: Color(0x99000000),
    shadowNear: Color(0x66000000),
    layer: Color(0xFF2A3246),
    layerBorder: Color(0x26EDE4CF),
    text: Color(0xFFEDE4CF),
    textSoft: Color(0xFFB7AE99),
    textFaint: Color(0xFF8A8472),
    separator: Color(0x29EDE4CF),
    surface: Color(0x14EDE4CF),
    action: Color(0xFFEDE4CF),
    overAction: Color(0xFF1B2131),
    walk: Color(0xFF93AAE6),
    bus: Color(0xFFF07459),
    live: Color(0xFF63C48D),
    scheduled: Color(0xFFAFA99A),
    alert: Color(0xFFE6A84A),
    alertTint: Color(0xFF3A3222),
    danger: Color(0xFFFF7A6B),
    cost: Color(0xFFE59AB0),
    map: MapStyle.boletoDark,
  );

  /// [skin]'s colors in light [b], with every ink that writes text made
  /// legible (WCAG AA, 4.5:1) on every background it is written on: the
  /// palettes are drawn by eye, and some of their greens, reds and faint
  /// greys fell short (Pocitos's line was 3.9:1 on its own sheet).
  static BondiColors forSkin(Skin skin, Brightness b) => switch (skin) {
    Skin.cielo => forSkin(skyAt(montevideoNow()).$1, b),
    _ =>
      _legibles[(skin, b, highContrastInk)] ??= _raw(
        skin,
        b,
      )._legible(highContrastInk ? 7.0 : 4.5),
  };

  static BondiColors _raw(Skin skin, Brightness b) => switch (skin) {
    Skin.rambla => b == Brightness.dark ? dark : light,
    Skin.boleto => b == Brightness.dark ? boletoDark : boletoLight,
    _ => _fromSky(Sky.of(skin, b)!),
  };

  static final _legibles = <(Skin, Brightness, bool), BondiColors>{};

  /// The backgrounds text is written on: the sheet (top, bottom, solid), the
  /// cards and rows on it.
  List<Color> get grounds => [
    sheetAbove,
    sheetBelow,
    sheetSolid,
    layer,
    Color.alphaBlend(surface, sheetSolid),
  ];

  BondiColors _legible([double min = 4.5]) {
    Color ink(Color c) => legibleOn(c, grounds, min);
    return BondiColors(
      brightness: brightness,
      sheetAbove: sheetAbove,
      sheetBelow: sheetBelow,
      sheetSolid: sheetSolid,
      borderLight: borderLight,
      borderShadow: borderShadow,
      shadow: shadow,
      shadowNear: shadowNear,
      layer: layer,
      layerBorder: layerBorder,
      text: ink(text),
      textSoft: ink(textSoft),
      textFaint: ink(textFaint),
      separator: separator,
      surface: surface,
      action: action,
      overAction: legibleOn(overAction, [action], min),
      walk: ink(walk),
      bus: ink(bus),
      live: ink(live),
      scheduled: ink(scheduled),
      alert: ink(alert),
      alertTint: alertTint,
      danger: ink(danger),
      cost: ink(cost),
      map: map,
    );
  }

  /// What to write on a fill of [fill] (a line badge, a filled chip): white
  /// if it reads, else the darkest ink.
  static Color onFill(Color fill) {
    const dark = Color(0xFF111318);
    final white = contrastRatio(Colors.white, fill);
    // With high contrast, whichever reads more.
    if (highContrastInk) {
      return white >= contrastRatio(dark, fill) ? Colors.white : dark;
    }
    return white >= 4.5 ? Colors.white : dark;
  }

  /// Rambla's colors under [k]'s light: near-white sheets that take a touch
  /// of the sky (lighter at the top, like the band), the sky's ink for text
  /// and action, its line, walk and live.
  static BondiColors _fromSky(Sky k) {
    final base = k.dark ? dark : light;
    Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
    // At night the sheets are the sky's own dark.
    final paper = k.dark ? mix(k.top, k.middle, 0.6) : Colors.white;
    final above = mix(paper, k.top, k.dark ? 0.25 : 0.07);
    final below = mix(paper, k.bottom, k.dark ? 0.35 : 0.12);
    return BondiColors(
      brightness: k.brightness,
      sheetAbove: above,
      sheetBelow: below,
      sheetSolid: mix(above, below, 0.5),
      borderLight: k.dark ? const Color(0x2EFFFFFF) : Colors.white,
      borderShadow: k.ink.withValues(alpha: k.dark ? 0.05 : 0.09),
      shadow: mix(k.ink, k.bottom, 0.3).withValues(alpha: k.dark ? 0.6 : 0.2),
      shadowNear: k.ink.withValues(alpha: k.dark ? 0.3 : 0.08),
      layer: mix(paper, k.middle, k.dark ? 0.55 : 0.28),
      layerBorder: k.ink.withValues(alpha: 0.07),
      text: k.ink,
      textSoft: k.soft,
      textFaint: mix(k.soft, below, 0.35),
      separator: k.ink.withValues(alpha: 0.09),
      surface: k.ink.withValues(alpha: 0.06),
      action: k.ink,
      overAction: k.dark ? k.top : mix(Colors.white, k.top, 0.25),
      walk: k.walk,
      bus: k.bus,
      live: k.live,
      scheduled: mix(k.soft, k.ink, 0.15),
      alert: k.alert ?? base.alert,
      alertTint: k.alert == null ? base.alertTint : mix(paper, k.alert!, 0.18),
      danger: base.danger,
      cost: base.cost,
      map: base.map.under(k),
    );
  }

  static BondiColors of(BuildContext context) =>
      Theme.of(context).extension<BondiColors>() ?? light;

  @override
  BondiColors copyWith() => this;

  @override
  BondiColors lerp(BondiColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

const _figures = [FontFeature.tabularFigures()];

ThemeData themeBondi(Brightness brightness, [Skin skin = Skin.rambla]) {
  final c = BondiColors.forSkin(skin, brightness);
  final look = BondiLook.forSkin(skin);
  double r(double v) => look.radius(v);
  final scheme = ColorScheme.fromSeed(
    seedColor: c.walk,
    brightness: brightness,
    primary: c.action,
    onPrimary: c.overAction,
    surface: c.sheetSolid,
    onSurface: c.text,
    error: c.danger,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.map.land,
    fontFamily: look.body,
    // Ink does not sparkle: on paper a touch darkens, flat.
    splashFactory:
        look.printed ? InkRipple.splashFactory : InkSparkle.splashFactory,
  );
  // Under a sky the main button is a pill, like the sheets' soft corners.
  final OutlinedBorder mainShape =
      look.sky != null
          ? const StadiumBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(r(20)));
  final t = base.textTheme.apply(bodyColor: c.text, displayColor: c.text);
  final round = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(r(16)),
  );
  return base.copyWith(
    extensions: [c, look],
    textTheme: _printedTitles(
      look,
      t.copyWith(
        displaySmall: t.displaySmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          fontFeatures: _figures,
        ),
        headlineMedium: t.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          fontFeatures: _figures,
        ),
        headlineSmall: t.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: t.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: t.bodyLarge?.copyWith(fontSize: 17, height: 1.35),
        bodyMedium: t.bodyMedium?.copyWith(
          fontSize: 15,
          height: 1.35,
          color: c.textSoft,
        ),
        labelLarge: t.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(58),
        shape: mainShape,
        backgroundColor: c.action,
        foregroundColor: c.overAction,
        elevation: 0,
        textStyle: look.label(
          t.labelLarge!.copyWith(
            fontSize: look.printed ? 19 : 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: round,
        side: BorderSide(color: c.separator, width: 1.5),
        foregroundColor: c.text,
        textStyle: t.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: round,
        foregroundColor: c.walk,
        textStyle: t.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.text,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor:
          brightness == Brightness.dark
              ? const Color(0xFF2A2E36)
              : const Color(0xFF1B1E24),
      contentTextStyle: t.bodyLarge?.copyWith(
        color: Colors.white,
        fontSize: 16,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r(16))),
      elevation: 0,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.sheetSolid,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r(28))),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.sheetSolid,
      shape:
          look.printed
              ? const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(5)),
              )
              : null,
    ),
    dividerTheme: DividerThemeData(color: c.separator, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.walk),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      hintStyle: TextStyle(color: c.textFaint),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(r(14)),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(r(14)),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(r(14)),
        borderSide: BorderSide(color: c.walk, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
    ),
  );
}

/// Titles in the style's letter: Boleto's condensed print, a sky's own
/// (running text stays in the body letter).
TextTheme _printedTitles(BondiLook look, TextTheme t) {
  if (!look.printed && look.sky == null) return t;
  TextStyle? f(TextStyle? s) => s == null ? null : look.title(s);
  return t.copyWith(
    displaySmall: f(t.displaySmall),
    headlineMedium: f(t.headlineMedium),
    headlineSmall: f(t.headlineSmall),
    titleLarge: f(t.titleLarge),
    titleMedium: f(t.titleMedium),
  );
}

/// WCAG contrast ratio between two opaque colors (1 to 21).
/// High contrast (the phone's or the app's setting): every ink at 7:1
/// (WCAG AAA) instead of 4.5:1. Pinned when the app builds, like the style.
bool highContrastInk = false;

void pinContrast(bool high) => highContrastInk = high;

double contrastRatio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// [fg], or the nearest shade of it (toward black on light grounds, toward
/// white on dark ones) that reaches [min] on every one of [grounds].
Color legibleOn(Color fg, List<Color> grounds, [double min = 4.5]) {
  bool reads(Color c) => grounds.every((g) => contrastRatio(c, g) >= min);
  if (reads(fg)) return fg;
  final light =
      grounds.map((g) => g.computeLuminance()).reduce((a, b) => a + b) /
          grounds.length >
      0.3;
  final toward = light ? Colors.black : Colors.white;
  for (var t = 0.02; t < 1; t += 0.02) {
    final c = Color.lerp(fg, toward, t)!;
    if (reads(c)) return c;
  }
  return toward;
}
