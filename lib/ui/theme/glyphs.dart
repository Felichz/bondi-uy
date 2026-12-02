// Icons by style. Rambla uses the rounded Material icons; Boleto draws its
// own pictograms for what the trip is made of (the bus, the person walking or
// hurrying, the stop sign, the destination flag), like the signs on a stop,
// and uses the square-cornered ("sharp") Material icons for the rest.
//
// Everything goes through [BIcon] (widgets) and [paintIcon] (the map), so a
// style changes every icon of the app in one place.

import 'package:flutter/material.dart';

import 'look.dart';

/// The pictograms Boleto draws itself, on a 24 × 24 grid.
enum Glyph { bus, walk, run, stop, flag }

Glyph? _glyphOf(IconData i) {
  if (i.fontFamily != 'MaterialIcons') return null;
  final p = i.codePoint;
  if (p == Icons.directions_bus_rounded.codePoint ||
      p == Icons.directions_bus.codePoint ||
      p == Icons.directions_bus_outlined.codePoint) {
    return Glyph.bus;
  }
  if (p == Icons.directions_walk_rounded.codePoint) return Glyph.walk;
  if (p == Icons.directions_run_rounded.codePoint) return Glyph.run;
  if (p == Icons.hail_rounded.codePoint) return Glyph.stop;
  if (p == Icons.flag_rounded.codePoint || p == Icons.flag.codePoint) {
    return Glyph.flag;
  }
  return null;
}

/// Rounded -> square-cornered, for Boleto.
final Map<int, IconData> _sharp = {
  for (final (a, b) in const [
    (Icons.close_rounded, Icons.close_sharp),
    (Icons.check_rounded, Icons.check_sharp),
    (Icons.schedule_rounded, Icons.schedule_sharp),
    (Icons.my_location_rounded, Icons.my_location_sharp),
    (Icons.warning_amber_rounded, Icons.warning_amber_sharp),
    (Icons.place_rounded, Icons.place_sharp),
    (Icons.place_outlined, Icons.place_sharp),
    (Icons.north_rounded, Icons.north_sharp),
    (Icons.south_rounded, Icons.south_sharp),
    (Icons.navigation_rounded, Icons.navigation_sharp),
    (Icons.navigation_outlined, Icons.navigation_sharp),
    (Icons.chevron_right_rounded, Icons.chevron_right_sharp),
    (Icons.chevron_left_rounded, Icons.chevron_left_sharp),
    (Icons.bolt_rounded, Icons.bolt_sharp),
    (Icons.arrow_back_rounded, Icons.arrow_back_sharp),
    (Icons.tune_rounded, Icons.tune_sharp),
    (Icons.swap_vert_rounded, Icons.swap_vert_sharp),
    (Icons.search_rounded, Icons.search_sharp),
    (Icons.expand_more_rounded, Icons.expand_more_sharp),
    (Icons.keyboard_arrow_up_rounded, Icons.keyboard_arrow_up_sharp),
    (Icons.keyboard_arrow_down_rounded, Icons.keyboard_arrow_down_sharp),
    (Icons.check_circle_rounded, Icons.check_circle_sharp),
    (Icons.auto_awesome_rounded, Icons.auto_awesome_sharp),
    (Icons.radio_button_checked_rounded, Icons.radio_button_checked_sharp),
    (Icons.radio_button_off_rounded, Icons.radio_button_off_sharp),
    (Icons.person_pin_circle_rounded, Icons.person_pin_circle_sharp),
    (Icons.format_list_bulleted_rounded, Icons.format_list_bulleted_sharp),
    (Icons.notifications_active_rounded, Icons.notifications_active_sharp),
    (Icons.light_mode_rounded, Icons.light_mode_sharp),
    (Icons.dark_mode_rounded, Icons.dark_mode_sharp),
    (Icons.brightness_auto_rounded, Icons.brightness_auto_sharp),
    (Icons.location_off_rounded, Icons.location_off_sharp),
    (Icons.cloud_off_rounded, Icons.cloud_off_sharp),
    (Icons.trip_origin_rounded, Icons.trip_origin_sharp),
    (Icons.settings_rounded, Icons.settings_sharp),
    (
      Icons.subdirectory_arrow_right_rounded,
      Icons.subdirectory_arrow_right_sharp,
    ),
  ])
    a.codePoint: b,
};

IconData _forSkin(IconData i, Skin s) =>
    s == Skin.boleto && i.fontFamily == 'MaterialIcons'
        ? (_sharp[i.codePoint] ?? i)
        : i;

/// An [Icon] that follows the style.
class BIcon extends StatelessWidget {
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  const BIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final i = icon;
    final skin = BondiLook.of(context).skin;
    final glyph = i == null || skin != Skin.boleto ? null : _glyphOf(i);
    if (glyph == null) {
      return Icon(
        i == null ? null : _forSkin(i, skin),
        size: size,
        color: color,
        semanticLabel: semanticLabel,
      );
    }
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final paint = CustomPaint(
      size: Size.square(s),
      painter: _GlyphPainter(glyph, color ?? theme.color ?? Colors.black),
    );
    return semanticLabel == null
        ? ExcludeSemantics(child: paint)
        : Semantics(label: semanticLabel, child: paint);
  }
}

class _GlyphPainter extends CustomPainter {
  final Glyph glyph;
  final Color color;
  const _GlyphPainter(this.glyph, this.color);

  @override
  void paint(Canvas canvas, Size size) =>
      paintGlyph(canvas, glyph, size.center(Offset.zero), size.width, color);

  @override
  bool shouldRepaint(_GlyphPainter o) => o.glyph != glyph || o.color != color;
}

/// Draws [i] as the style wants it, centered on [center] at [size] px (the
/// same box a Material icon of that size takes). Returns false if it is not
/// one of Boleto's pictograms (the caller then draws the icon font).
bool paintGlyphFor(
  Canvas canvas,
  IconData i,
  Skin skin,
  Offset center,
  double size,
  Color color,
) {
  final g = skin == Skin.boleto ? _glyphOf(i) : null;
  if (g == null) return false;
  paintGlyph(canvas, g, center, size, color);
  return true;
}

/// The icon to draw with the icon font for [i] in [skin].
IconData iconForSkin(IconData i, Skin skin) => _forSkin(i, skin);

void paintGlyph(
  Canvas canvas,
  Glyph g,
  Offset center,
  double size,
  Color color,
) {
  final k = size / 24;
  canvas
    ..save()
    ..translate(center.dx - size / 2, center.dy - size / 2)
    ..scale(k);
  final fill = Paint()..color = color;
  final line =
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
  switch (g) {
    case Glyph.bus:
      canvas.drawPath(_bus, fill);
    case Glyph.walk:
      canvas.drawCircle(const Offset(13.6, 3.8), 2.2, fill);
      canvas.drawPath(_walk, line..strokeWidth = 2.5);
    case Glyph.run:
      canvas.drawCircle(const Offset(15.6, 3.6), 2.3, fill);
      canvas.drawPath(_run, line..strokeWidth = 2.7);
    case Glyph.stop:
      canvas.drawPath(_stopSign, fill);
      canvas.drawPath(_stopPole, line..strokeWidth = 2.4);
    case Glyph.flag:
      canvas.drawPath(_flagCloth, fill);
      canvas.drawPath(_flagPole, line..strokeWidth = 2.4);
  }
  canvas.restore();
}

// --- the drawings (24 × 24) ---------------------------------------------

/// A city bus seen from the side, heading right: three windows, the front
/// door, the windscreen, two wheels in their arches.
final Path _bus = () {
  final body =
      Path()..addRRect(
        RRect.fromLTRBAndCorners(
          1.2,
          4.6,
          22.8,
          17.4,
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(4.5),
          bottomLeft: const Radius.circular(1.6),
          bottomRight: const Radius.circular(1.6),
        ),
      );
  final holes =
      Path()
        ..addRRect(_r(3.0, 6.8, 6.6, 11.0, 0.8))
        ..addRRect(_r(7.6, 6.8, 11.2, 11.0, 0.8))
        ..addRRect(_r(12.2, 6.8, 15.0, 11.0, 0.8))
        // The front door, down to the step.
        ..addRRect(_r(16.0, 6.8, 18.2, 15.6, 0.6))
        ..addRRect(
          RRect.fromLTRBAndCorners(
            19.2,
            6.8,
            21.3,
            11.6,
            topLeft: const Radius.circular(0.6),
            topRight: const Radius.circular(2.4),
            bottomLeft: const Radius.circular(0.6),
            bottomRight: const Radius.circular(0.6),
          ),
        )
        // Wheel arches.
        ..addOval(Rect.fromCircle(center: const Offset(6.4, 17.6), radius: 3.1))
        ..addOval(
          Rect.fromCircle(center: const Offset(16.8, 17.6), radius: 3.1),
        );
  final wheels =
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(6.4, 17.8), radius: 2.3))
        ..addOval(
          Rect.fromCircle(center: const Offset(16.8, 17.8), radius: 2.3),
        );
  final hubs =
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(6.4, 17.8), radius: 0.8))
        ..addOval(
          Rect.fromCircle(center: const Offset(16.8, 17.8), radius: 0.8),
        );
  return Path.combine(
    PathOperation.difference,
    Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.difference, body, holes),
      wheels,
    ),
    hubs,
  );
}();

RRect _r(double l, double t, double r, double b, double radius) =>
    RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));

/// A person walking, the signage way: one stroke for the body and the
/// limbs, mid-stride.
final Path _walk =
    Path()
      // Torso, slightly forward.
      ..moveTo(13.0, 7.4)
      ..lineTo(11.6, 13.4)
      // Back leg, pushing off.
      ..moveTo(11.6, 13.4)
      ..lineTo(9.6, 17.0)
      ..lineTo(7.2, 21.2)
      // Front leg, reaching.
      ..moveTo(11.6, 13.4)
      ..lineTo(14.2, 16.8)
      ..lineTo(15.4, 21.2)
      // Arms swinging, opposite to the legs.
      ..moveTo(12.8, 8.6)
      ..lineTo(10.0, 11.0)
      ..lineTo(8.8, 13.6)
      ..moveTo(12.8, 8.6)
      ..lineTo(15.4, 10.8)
      ..lineTo(17.6, 11.6);

/// Hurrying: leaning forward, long stride, arms bent.
final Path _run =
    Path()
      ..moveTo(14.6, 7.2)
      ..lineTo(11.8, 12.8)
      ..moveTo(11.8, 12.8)
      ..lineTo(7.8, 14.6)
      ..lineTo(5.0, 19.2)
      ..moveTo(11.8, 12.8)
      ..lineTo(14.8, 16.2)
      ..lineTo(13.4, 21.4)
      ..moveTo(14.0, 8.6)
      ..lineTo(10.4, 9.6)
      ..lineTo(8.2, 12.2)
      ..moveTo(14.0, 8.6)
      ..lineTo(17.4, 11.2)
      ..lineTo(19.8, 9.8);

/// The stop's sign on its pole, a small bus cut into it.
final Path _stopSign = Path.combine(
  PathOperation.difference,
  Path()..addRRect(_r(5.0, 1.4, 19.0, 11.4, 1.4)),
  // A bus silhouette: the body with its wheels hanging from it, so it does
  // not read as a face.
  Path.combine(
    PathOperation.union,
    Path()..addRRect(
      RRect.fromLTRBAndCorners(
        7.2,
        3.6,
        16.8,
        8.0,
        topLeft: const Radius.circular(0.8),
        topRight: const Radius.circular(2.0),
        bottomLeft: const Radius.circular(0.4),
        bottomRight: const Radius.circular(0.4),
      ),
    ),
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(9.6, 8.3), radius: 1.2))
      ..addOval(Rect.fromCircle(center: const Offset(14.4, 8.3), radius: 1.2)),
  ),
);

final Path _stopPole =
    Path()
      ..moveTo(12, 11.4)
      ..lineTo(12, 22.2)
      ..moveTo(8.6, 22.2)
      ..lineTo(15.4, 22.2);

/// The destination: a pennant on its pole.
final Path _flagCloth =
    Path()
      ..moveTo(7.2, 2.6)
      ..lineTo(20.0, 7.4)
      ..lineTo(7.2, 12.2)
      ..close();

final Path _flagPole =
    Path()
      ..moveTo(6.2, 2.4)
      ..lineTo(6.2, 21.8);
