// The sky styles (docs/temas.md): one atmosphere each, one title letter with
// character, two colors that matter (ink and the line), and nothing else.
// The sky is a band at the top of the screen, over the map, that fades into
// it; the map and the sheets take a little of its light.
//
// Each sky is a family with a light and a dark version (Atardecer and
// Crepúsculo, Bruma and Madrugada, Pocitos and Noche, Jacarandá by day and by
// night, Lluvia and Tormenta): the same letter, the light changes. Light or
// dark is chosen like in Rambla.
//
// "Cielo" is not a sky of its own: it picks one, and its light, by the hour
// of the sun in Montevideo.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'look.dart';
import 'theme_preference.dart';

/// What each sky draws in its band (its one gesture).
enum Sign { sun, fog, horizon, moon, petals, rain }

@immutable
class Sky {
  final Brightness brightness;

  /// The band, from the top of the screen down.
  final Color top;
  final Color middle;
  final Color bottom;

  /// Text and the main action.
  final Color ink;
  final Color soft;

  /// The bus line (its color must not get lost in the sky), walking, live.
  final Color bus;
  final Color walk;
  final Color live;

  /// "Careful": amber, unless amber is already something else in this sky.
  final Color? alert;

  /// The map's land and water take this light.
  final Color land;
  final Color water;

  final Sign sign;

  /// Title letters.
  final String font;
  final FontWeight weight;

  /// Variable font: the weight goes by FontVariation.
  final bool variable;
  final double scale;
  final double spacing;

  const Sky({
    required this.brightness,
    required this.top,
    required this.middle,
    required this.bottom,
    required this.ink,
    required this.soft,
    required this.bus,
    required this.walk,
    required this.live,
    this.alert,
    required this.land,
    required this.water,
    required this.sign,
    required this.font,
    this.weight = FontWeight.w400,
    this.variable = false,
    this.scale = 1,
    this.spacing = 0,
  });

  bool get dark => brightness == Brightness.dark;

  /// La Rambla at 19:40: peach to lilac, the sun low.
  static const atardecer = Sky(
    brightness: Brightness.light,
    top: Color(0xFFFFD9B8),
    middle: Color(0xFFF6B7A6),
    bottom: Color(0xFFC9A7D8),
    ink: Color(0xFF3A2B4F),
    soft: Color(0xFF75617F),
    bus: Color(0xFFD23C5C),
    walk: Color(0xFF4A55C4),
    live: Color(0xFF1E8467),
    land: Color(0xFFF7E3D8),
    water: Color(0xFFC9C3E6),
    sign: Sign.sun,
    font: 'Fraunces',
    weight: FontWeight.w500,
    variable: true,
    scale: 1.04,
    spacing: -0.3,
  );

  /// Fog over the bay in the morning: pearl and pale blue.
  static const bruma = Sky(
    brightness: Brightness.light,
    top: Color(0xFFEEF1F4),
    middle: Color(0xFFDCE4EA),
    bottom: Color(0xFFCBD6DF),
    ink: Color(0xFF26364A),
    soft: Color(0xFF627082),
    bus: Color(0xFFC24A3E),
    walk: Color(0xFF2F5FBF),
    live: Color(0xFF1F7F63),
    land: Color(0xFFEEF1F3),
    water: Color(0xFFC7D7E3),
    sign: Sign.fog,
    font: 'Newsreader',
    weight: FontWeight.w500,
    variable: true,
    scale: 1.08,
    spacing: -0.2,
  );

  /// Summer noon at Pocitos: sea, then sand.
  static const pocitos = Sky(
    brightness: Brightness.light,
    top: Color(0xFFBFE6EC),
    middle: Color(0xFFE9F3EE),
    bottom: Color(0xFFF5E8D2),
    ink: Color(0xFF0E3B5C),
    soft: Color(0xFF4A6A7C),
    bus: Color(0xFFE2483A),
    walk: Color(0xFF1E6FD9),
    live: Color(0xFF0E8A69),
    land: Color(0xFFF6F1E6),
    water: Color(0xFFA9DCE4),
    sign: Sign.horizon,
    font: 'Bricolage Grotesque',
    weight: FontWeight.w600,
    variable: true,
    spacing: -0.1,
  );

  /// Pocitos at night, a summer night after ten: indigo and plum, a crescent
  /// moon. The line is the coral of a street lamp.
  static const noche = Sky(
    brightness: Brightness.dark,
    top: Color(0xFF1C1B3A),
    middle: Color(0xFF2B2550),
    bottom: Color(0xFF3B2D55),
    ink: Color(0xFFF3E9DA),
    soft: Color(0xFFB5A9C6),
    bus: Color(0xFFFF8A6B),
    walk: Color(0xFF8FA8FF),
    live: Color(0xFF5FD4A0),
    alert: Color(0xFFF5CF5A),
    land: Color(0xFF1B1A33),
    water: Color(0xFF15183A),
    sign: Sign.moon,
    font: 'Bricolage Grotesque',
    weight: FontWeight.w600,
    variable: true,
    spacing: -0.1,
  );

  // The dark versions. Their lines are coral or pink, near amber: "careful"
  // turns yellow in all of them.

  /// After the sun has gone: plum to rose, the sun's last glow low down.
  static const crepusculo = Sky(
    brightness: Brightness.dark,
    top: Color(0xFF2A1F45),
    middle: Color(0xFF4A2B5C),
    bottom: Color(0xFF7A3F62),
    ink: Color(0xFFF6E6DA),
    soft: Color(0xFFC9B1C4),
    bus: Color(0xFFFF7A8A),
    walk: Color(0xFF9DA8FF),
    live: Color(0xFF63D2A6),
    alert: Color(0xFFF5CF5A),
    land: Color(0xFF211A33),
    water: Color(0xFF1D1A40),
    sign: Sign.sun,
    font: 'Fraunces',
    weight: FontWeight.w500,
    variable: true,
    scale: 1.04,
    spacing: -0.3,
  );

  /// Before dawn: the fog still there, blue-grey in the dark.
  static const madrugada = Sky(
    brightness: Brightness.dark,
    top: Color(0xFF1B2430),
    middle: Color(0xFF263241),
    bottom: Color(0xFF34445A),
    ink: Color(0xFFE8EEF3),
    soft: Color(0xFFA9B6C4),
    bus: Color(0xFFFF7B6B),
    walk: Color(0xFF8FB2FF),
    live: Color(0xFF5ED1A0),
    alert: Color(0xFFF5CF5A),
    land: Color(0xFF19202A),
    water: Color(0xFF142235),
    sign: Sign.fog,
    font: 'Newsreader',
    weight: FontWeight.w500,
    variable: true,
    scale: 1.08,
    spacing: -0.2,
  );

  /// The jacarandas under the street lamps.
  static const jacarandaNoche = Sky(
    brightness: Brightness.dark,
    top: Color(0xFF221A3A),
    middle: Color(0xFF31244F),
    bottom: Color(0xFF46336A),
    ink: Color(0xFFEFE7FA),
    soft: Color(0xFFB9ACD0),
    bus: Color(0xFFFF7F9B),
    walk: Color(0xFF9AAEFF),
    live: Color(0xFF66D4A4),
    alert: Color(0xFFF5CF5A),
    land: Color(0xFF1E1830),
    water: Color(0xFF1A1A40),
    sign: Sign.petals,
    font: 'DM Serif Display',
    scale: 1.08,
  );

  /// A rainy night.
  static const tormenta = Sky(
    brightness: Brightness.dark,
    top: Color(0xFF151B22),
    middle: Color(0xFF1F2730),
    bottom: Color(0xFF2C3642),
    ink: Color(0xFFE6EAEE),
    soft: Color(0xFFA3ADB8),
    bus: Color(0xFFFF7E66),
    walk: Color(0xFF8FB0F0),
    live: Color(0xFF5CCB9B),
    alert: Color(0xFFF5CF5A),
    land: Color(0xFF171C22),
    water: Color(0xFF121C28),
    sign: Sign.rain,
    font: 'Young Serif',
    scale: 0.92,
    spacing: -0.2,
  );

  /// November in Montevideo, when the jacarandas bloom.
  static const jacaranda = Sky(
    brightness: Brightness.light,
    top: Color(0xFFE9E1F5),
    middle: Color(0xFFDCCFF0),
    bottom: Color(0xFFF4EFF8),
    ink: Color(0xFF3B2E5A),
    soft: Color(0xFF6F6289),
    bus: Color(0xFFC93C5B),
    walk: Color(0xFF2F62C9),
    live: Color(0xFF1F8A66),
    land: Color(0xFFF2EEF6),
    water: Color(0xFFCDD3F0),
    sign: Sign.petals,
    font: 'DM Serif Display',
    scale: 1.08,
  );

  /// A grey winter afternoon, rain.
  static const lluvia = Sky(
    brightness: Brightness.light,
    top: Color(0xFFC7CFD8),
    middle: Color(0xFFD6DCE3),
    bottom: Color(0xFFE4E7EC),
    ink: Color(0xFF2B3440),
    soft: Color(0xFF606B78),
    bus: Color(0xFFD2513C),
    walk: Color(0xFF2E63B8),
    live: Color(0xFF1E7F60),
    land: Color(0xFFEDEFF1),
    water: Color(0xFFBCC8D4),
    sign: Sign.rain,
    font: 'Young Serif',
    scale: 0.92,
    spacing: -0.2,
  );

  /// The sky of [s] in the light [b] (null for the styles that are not
  /// skies).
  static Sky? of(Skin s, [Brightness b = Brightness.light]) {
    final dark = b == Brightness.dark;
    return switch (s) {
      Skin.atardecer => dark ? crepusculo : atardecer,
      Skin.bruma => dark ? madrugada : bruma,
      Skin.pocitos => dark ? noche : pocitos,
      Skin.jacaranda => dark ? jacarandaNoche : jacaranda,
      Skin.lluvia => dark ? tormenta : lluvia,
      Skin.rambla || Skin.boleto || Skin.cielo => null,
    };
  }
}

// ---------------------------------------------------------------------------
// Cielo: the sky by the hour
// ---------------------------------------------------------------------------

const _lat = -34.9;
const _lon = -56.16;

/// Montevideo's wall-clock time (UTC−3 all year, no daylight saving), as a
/// DateTime whose fields are that time; on any phone, wherever it is set.
DateTime montevideoNow() =>
    DateTime.now().toUtc().subtract(const Duration(hours: 3));

/// Sunrise and sunset in Montevideo on [day], in minutes after midnight
/// (NOAA's approximation: within a couple of minutes, plenty here).
(double, double) sunMinutes(DateTime day) {
  final n = day.difference(DateTime(day.year)).inDays + 1;
  final g = 2 * math.pi / 365 * (n - 1);
  final eq =
      229.18 *
      (0.000075 +
          0.001868 * math.cos(g) -
          0.032077 * math.sin(g) -
          0.014615 * math.cos(2 * g) -
          0.040849 * math.sin(2 * g));
  final decl =
      0.006918 -
      0.399912 * math.cos(g) +
      0.070257 * math.sin(g) -
      0.006758 * math.cos(2 * g) +
      0.000907 * math.sin(2 * g) -
      0.002697 * math.cos(3 * g) +
      0.00148 * math.sin(3 * g);
  final lat = _lat * math.pi / 180;
  final ha =
      math.acos(
        math.cos(90.833 * math.pi / 180) / (math.cos(lat) * math.cos(decl)) -
            math.tan(lat) * math.tan(decl),
      ) *
      180 /
      math.pi;
  const offset = -3 * 60;
  return (
    720 - 4 * (_lon + ha) - eq + offset,
    720 - 4 * (_lon - ha) - eq + offset,
  );
}

/// The sky and its light for [now] (Montevideo time):
/// - night (Pocitos at night) until an hour and a half before sunrise;
/// - Madrugada (the fog in the dark) until 20 minutes before it;
/// - Bruma for the first two hours of the day;
/// - the beach (in November, the jacarandas) until an hour and a half before
///   sunset;
/// - Atardecer until half an hour after sunset;
/// - Crepúsculo for the next hour;
/// - night.
(Skin, Brightness) skyAt(DateTime now) {
  final t = now.hour * 60 + now.minute;
  final phases = skyPhases(now);
  return phases.lastWhere((p) => p.$1 <= t).$2;
}

/// The skies of [day], each from the minute it starts (the first, night,
/// from midnight). Each change is at least an hour after the one before.
List<(double, (Skin, Brightness))> skyPhases(DateTime day) {
  const light = Brightness.light, dark = Brightness.dark;
  final (rise, set) = sunMinutes(day);
  return [
    (0.0, (Skin.pocitos, dark)),
    (rise - 90, (Skin.bruma, dark)),
    (rise - 20, (Skin.bruma, light)),
    (
      rise + 120,
      (day.month == DateTime.november ? Skin.jacaranda : Skin.pocitos, light),
    ),
    (set - 90, (Skin.atardecer, light)),
    (set + 30, (Skin.atardecer, dark)),
    (set + 90, (Skin.pocitos, dark)),
  ];
}

/// Minutes on each side of a change of sky over which the light goes from
/// one to the other.
const skyDriftMinutes = 30.0;

/// Near a change of sky, the other sky (the next one, or the one just gone)
/// and how much of its light is in the air: 0 [skyDriftMinutes] away, a half
/// at the change itself, so the light is the same on both sides of it. Null
/// when no change is near. The letters, sheets and inks change at once (a
/// half-way ink on a half-way sheet would be grey on grey): what drifts is
/// the sky's band, a tint of its light on the map and the page around the
/// phone.
((Skin, Brightness), double)? skyDriftAt(DateTime now) {
  final t =
      now.hour * 60 + now.minute + now.second / 60 + now.millisecond / 60000;
  final phases = skyPhases(now);
  for (var k = 1; k < phases.length; k++) {
    final d = t - phases[k].$1;
    if (d.abs() >= skyDriftMinutes) continue;
    return d < 0
        ? (phases[k].$2, 0.5 * (1 + d / skyDriftMinutes))
        : (phases[k - 1].$2, 0.5 * (1 - d / skyDriftMinutes));
  }
  return null;
}

/// The clock "Cielo" looks at (tests and the demo pin it).
final skyClockProvider = Provider<DateTime Function()>((_) => montevideoNow);

/// A beat every minute, only while "Cielo" is chosen (tests pin the clock
/// and leave it still).
final skyTickProvider = StreamProvider.autoDispose<int>(
  (_) => Stream.periodic(const Duration(minutes: 1), (i) => i),
);

/// How far the web demo's "play the day" button has moved the sky's clock
/// ahead (zero: the real time).
final skyOffsetProvider = StateProvider<Duration>((_) => Duration.zero);

/// The time the sky shows: the clock, moved by [skyOffsetProvider].
final skyTimeProvider = Provider<DateTime>((ref) {
  ref.watch(skyTickProvider);
  return ref.watch(skyClockProvider)().add(ref.watch(skyOffsetProvider));
});

/// The hour's sky and its light ("Cielo").
final skyNowProvider = Provider<(Skin, Brightness)>(
  (ref) => skyAt(ref.watch(skyTimeProvider)),
);

/// With "Cielo" chosen, the other sky whose light is coming in or going
/// ([skyDriftAt]); null otherwise.
final skyDriftProvider = Provider<((Skin, Brightness), double)?>((ref) {
  if (ref.watch(skinProvider) != Skin.cielo) return null;
  return skyDriftAt(ref.watch(skyTimeProvider));
});

/// [skyDriftProvider] for the app itself: not while a style is held down to
/// preview it.
final appSkyDriftProvider = Provider<((Skin, Brightness), double)?>((ref) {
  if (ref.watch(skinPreviewProvider) != null) return null;
  return ref.watch(skyDriftProvider);
});

/// A style held down in Settings to preview it (with its light, if the
/// choice has one); null when nothing is held.
final skinPreviewProvider = StateProvider<(Skin, Brightness?)?>((_) => null);

/// The style drawn: the one held down, else the chosen one; "Cielo" resolved
/// to the hour's sky.
final resolvedSkinProvider = Provider<Skin>((ref) {
  final held = ref.watch(skinPreviewProvider);
  final Skin s = held == null ? ref.watch(skinProvider) : held.$1;
  return s == Skin.cielo ? ref.watch(skyNowProvider).$1 : s;
});

/// Light or dark as drawn: the held style's, "Cielo"'s by the hour, else the
/// person's choice (automatic, light or dark).
final resolvedModeProvider = Provider<ThemeMode>((ref) {
  ThemeMode of(Brightness b) =>
      b == Brightness.dark ? ThemeMode.dark : ThemeMode.light;
  final preview = ref.watch(skinPreviewProvider);
  if (preview?.$2 != null) return of(preview!.$2!);
  final Skin s = preview == null ? ref.watch(skinProvider) : preview.$1;
  if (s == Skin.cielo) return of(ref.watch(skyNowProvider).$2);
  return ref.watch(preferenceThemeProvider);
});

/// The style and light the person chose, without the one held down for a
/// preview ("Cielo" resolved by the hour). The web page around the phone
/// follows this, so a preview only changes the phone.
final chosenLookProvider = Provider<(Skin, ThemeMode)>((ref) {
  final s = ref.watch(skinProvider);
  if (s != Skin.cielo) return (s, ref.watch(preferenceThemeProvider));
  final (sky, b) = ref.watch(skyNowProvider);
  return (sky, b == Brightness.dark ? ThemeMode.dark : ThemeMode.light);
});

// ---------------------------------------------------------------------------
// The band
// ---------------------------------------------------------------------------

/// The sky at the top of the screen, fading into the map. Draws nothing for
/// the styles that are not skies. With "Cielo", near a change of sky, the
/// other sky's band shows through it ([skyDriftAt]).
class SkyBand extends ConsumerWidget {
  const SkyBand({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sky = Sky.of(
      BondiLook.of(context).skin,
      Theme.of(context).brightness,
    );
    if (sky == null) return const SizedBox.shrink();
    final drift = ref.watch(appSkyDriftProvider);
    final other = drift == null ? null : Sky.of(drift.$1.$1, drift.$1.$2);
    final top = MediaQuery.paddingOf(context).top;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          key: const ValueKey('sky-band'),
          height: top + 220,
          width: double.infinity,
          child: CustomPaint(
            painter: _BandPainter(sky),
            foregroundPainter:
                other == null ? null : _BandPainter(other, drift!.$2),
          ),
        ),
      ),
    );
  }
}

/// A bell-shaped fade, as (stop, strength): e^(−3·t²), eased to nothing at
/// the rim by (1 − t²)², so neither the strength nor its slope breaks there
/// (a cut-off bell still showed the disc's edge).
final _bell = [
  for (var i = 0; i <= 16; i++)
    (
      i / 16,
      math.exp(-3 * (i / 16) * (i / 16)) * math.pow(1 - (i / 16) * (i / 16), 2),
    ),
];

class _BandPainter extends CustomPainter {
  final Sky sky;

  /// Drawn this much (another sky's band, showing through).
  final double strength;
  const _BandPainter(this.sky, [this.strength = 1]);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (strength < 1) {
      canvas.saveLayer(
        rect,
        Paint()..color = Color.fromRGBO(0, 0, 0, strength.clamp(0, 1)),
      );
      _paint(canvas, size);
      canvas.restore();
    } else {
      _paint(canvas, size);
    }
  }

  void _paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            sky.top,
            sky.middle.withValues(alpha: 0.82),
            sky.bottom.withValues(alpha: 0.35),
            sky.bottom.withValues(alpha: 0),
          ],
          stops: const [0, 0.38, 0.72, 1],
        ).createShader(rect),
    );
    // The gesture lives in the upper half, where the band is still sky.
    final w = size.width;
    final h = size.height;
    switch (sky.sign) {
      case Sign.sun when sky.dark:
        // Gone below the horizon: only its glow, low, warm and wide. It
        // fades like light does (a bell, not a straight ramp: a ramp leaves
        // the rim of a disc in sight) and spreads along the horizon.
        const glow = Color(0xFFF2A07B);
        // Wide and faint, and blurred on top: seen from the front it read
        // as a spot.
        const radius = 230.0;
        final c = Offset(w * 0.8, h * 0.5);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.scale(1, 0.45);
        canvas.drawCircle(
          Offset.zero,
          radius,
          Paint()
            ..shader = RadialGradient(
              colors: [
                for (final t in _bell) glow.withValues(alpha: 0.26 * t.$2),
              ],
              stops: [for (final t in _bell) t.$1],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
        );
        canvas.restore();
      case Sign.sun:
        final c = Offset(w * 0.8, h * 0.42);
        canvas.drawCircle(
          c,
          58,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFFF1D6).withValues(alpha: 0.55),
                const Color(0xFFFFF1D6).withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: c, radius: 58)),
        );
        canvas.drawCircle(
          c,
          30,
          Paint()..color = const Color(0xFFFFF4E0).withValues(alpha: 0.85),
        );
      case Sign.fog:
        // Soft-edged: fog, not bars.
        final p =
            Paint()
              ..color = Colors.white.withValues(alpha: sky.dark ? 0.14 : 0.6)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
        for (final (x, y, len, t) in [
          (-0.05, 0.34, 0.62, 13.0),
          (0.3, 0.48, 0.58, 9.0),
          (0.05, 0.6, 0.4, 7.0),
        ]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(w * x, h * y, w * len, t),
              Radius.circular(t / 2),
            ),
            p,
          );
        }
      case Sign.horizon:
        // The sea far off: a turquoise haze, no edge (a ruled line across
        // the map read as a drawing fault), and one short wave that fades
        // at both ends.
        final y = h * 0.5;
        const sea = Color(0xFF7CC3CF);
        final haze = Rect.fromLTWH(0, y - 12, w, 26);
        canvas.drawRect(
          haze,
          Paint()
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
            ..shader = LinearGradient(
              colors: [
                sea.withValues(alpha: 0),
                sea.withValues(alpha: 0.32),
                sea.withValues(alpha: 0.32),
                sea.withValues(alpha: 0),
              ],
              stops: const [0, 0.3, 0.7, 1],
            ).createShader(haze),
        );
        final from = w * 0.5, to = w * 0.94;
        final wave = Path()..moveTo(from, y + 4);
        for (var x = from; x < to; x += 28) {
          wave.quadraticBezierTo(x + 7, y + 1, x + 14, y + 4);
          wave.quadraticBezierTo(x + 21, y + 7, x + 28, y + 4);
        }
        canvas.drawPath(
          wave,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0),
                Colors.white.withValues(alpha: 0.8),
                Colors.white.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromLTRB(from, y, to + 28, y + 8)),
        );
      case Sign.moon:
        final c = Offset(w * 0.82, h * 0.36);
        final moon = Path()..addOval(Rect.fromCircle(center: c, radius: 15));
        final bite =
            Path()..addOval(
              Rect.fromCircle(center: c + const Offset(7, -5), radius: 14),
            );
        canvas.drawPath(
          Path.combine(PathOperation.difference, moon, bite),
          Paint()..color = sky.ink.withValues(alpha: 0.92),
        );
        final star = Paint()..color = sky.ink.withValues(alpha: 0.7);
        for (final (x, y, r) in [
          (0.12, 0.22, 1.3),
          (0.3, 0.45, 1.0),
          (0.45, 0.18, 1.4),
          (0.6, 0.5, 1.0),
          (0.68, 0.24, 1.1),
          (0.08, 0.55, 0.9),
          (0.93, 0.6, 1.0),
        ]) {
          canvas.drawCircle(Offset(w * x, h * y), r, star);
        }
      case Sign.petals:
        final p =
            Paint()..color = const Color(0xFFA98BDB).withValues(alpha: 0.7);
        for (final (x, y, a) in [
          (0.14, 0.3, 0.5),
          (0.34, 0.52, 1.1),
          (0.5, 0.24, -0.4),
          (0.7, 0.44, 0.2),
          (0.86, 0.28, 1.4),
          (0.24, 0.62, -1.0),
          (0.62, 0.66, 0.8),
          (0.94, 0.56, -0.2),
        ]) {
          canvas.save();
          canvas.translate(w * x, h * y);
          canvas.rotate(a);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 9, height: 5),
            p,
          );
          canvas.restore();
        }
      case Sign.rain:
        final p =
            Paint()
              ..color = Colors.white.withValues(alpha: sky.dark ? 0.3 : 0.65)
              ..strokeWidth = 1.2
              ..strokeCap = StrokeCap.round;
        final r = math.Random(7);
        for (var i = 0; i < 16; i++) {
          final o = Offset(
            w * r.nextDouble(),
            h * (0.15 + 0.5 * r.nextDouble()),
          );
          canvas.drawLine(o, o + const Offset(-4, 13), p);
        }
    }
  }

  @override
  bool shouldRepaint(_BandPainter o) => o.sky != sky || o.strength != strength;
}
