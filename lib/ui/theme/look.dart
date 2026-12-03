// The app's styles ("skins"): not only colors. Each one has its own letters,
// shapes, icons, map and way of answering a touch (docs/temas.md).
//
//   Rambla  the original: white (graphite at night), soft gradients and long
//           shadows, rounded system letters, rounded icons.
//   Boleto  the paper bus ticket: cream paper with grain and a printed rule,
//           ink (navy for text, red for the bus), condensed print letters in
//           capitals for titles, mono figures for lines and times, sheets
//           cut like a ticket stub, choices stamped like a rubber stamp,
//           pictogram icons. At night, the paper is navy and the ink cream.
//   Skies   Atardecer, Bruma, Pocitos, Jacarandá, Lluvia (sky.dart), each
//           with a dark version: Rambla's shapes and icons under a sky, one
//           title letter each.
//   Cielo   a choice, not a look: Rambla, light from 7:00 and dark from
//           19:00 (sky.dart).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/storage.dart';
import 'sky.dart';

enum Skin {
  rambla,
  boleto,
  cielo,
  atardecer,
  bruma,
  pocitos,
  jacaranda,
  lluvia,
}

/// How the chosen style draws things that are not colors.
@immutable
class BondiLook extends ThemeExtension<BondiLook> {
  final Skin skin;

  /// Running text (null: the system's).
  final String? body;

  /// Titles, labels, buttons.
  final String? display;

  /// Line numbers and times.
  final String? figures;

  const BondiLook._(this.skin, {this.body, this.display, this.figures});

  static const rambla = BondiLook._(Skin.rambla);
  static const boleto = BondiLook._(
    Skin.boleto,
    body: 'Barlow',
    display: 'Barlow Condensed',
    figures: 'IBM Plex Mono',
  );

  static BondiLook forSkin(Skin s) => switch (s) {
    Skin.rambla => rambla,
    Skin.boleto => boleto,
    // Only drawn resolved; if it ever arrives here, Rambla.
    Skin.cielo => forSkin(skyAt(montevideoNow()).$1),
    _ => _skies[s] ??= BondiLook._(s, display: Sky.of(s)!.font),
  };

  static final _skies = <Skin, BondiLook>{};

  static BondiLook of(BuildContext context) =>
      Theme.of(context).extension<BondiLook>() ?? rambla;

  bool get printed => skin == Skin.boleto;

  /// A sky style's sky, light version: its letter (the dark one has the
  /// same). Null for Rambla and Boleto.
  Sky? get sky => Sky.of(skin);

  /// A corner of [r] in this style: Boleto is cut paper, its corners are
  /// barely rounded (round buttons become small squares too).
  double radius(double r) => printed ? math.min(r, 5) : r;

  BorderRadius corners(BorderRadius r) =>
      printed
          ? BorderRadius.only(
            topLeft: Radius.circular(radius(r.topLeft.x)),
            topRight: Radius.circular(radius(r.topRight.x)),
            bottomLeft: Radius.circular(radius(r.bottomLeft.x)),
            bottomRight: Radius.circular(radius(r.bottomRight.x)),
          )
          : r;

  /// A title: in Boleto, condensed print letters; under a sky, its letter.
  TextStyle title(TextStyle s) {
    final k = sky;
    if (k != null) {
      return s.copyWith(
        fontFamily: k.font,
        fontWeight: k.weight,
        fontVariations:
            k.variable
                ? [FontVariation.weight(k.weight.value.toDouble())]
                : null,
        letterSpacing: k.spacing,
        fontSize: s.fontSize == null ? null : s.fontSize! * k.scale,
      );
    }
    return printed
        ? s.copyWith(
          fontFamily: display,
          fontWeight: _heavier(s.fontWeight),
          letterSpacing: 0.1,
          // Condensed letters are narrower: a bit larger reads the same.
          fontSize: s.fontSize == null ? null : s.fontSize! * 1.08,
        )
        : s;
  }

  /// A short label or button text: in Boleto, spaced capitals.
  TextStyle label(TextStyle s) =>
      printed
          ? s.copyWith(
            fontFamily: display,
            fontWeight: _heavier(s.fontWeight),
            letterSpacing: 0.9,
          )
          : s;

  /// What [label] shows: in Boleto, in capitals.
  String caps(String text) => printed ? text.toUpperCase() : text;

  /// Line numbers and times: in Boleto, the ticket's serial-number mono.
  TextStyle numbers(TextStyle s) =>
      printed ? s.copyWith(fontFamily: figures, letterSpacing: -0.3) : s;

  static FontWeight _heavier(FontWeight? w) =>
      (w == null || w.value < FontWeight.w600.value)
          ? FontWeight.w600
          : (w.value >= FontWeight.w800.value ? FontWeight.w700 : w);

  @override
  BondiLook copyWith() => this;

  @override
  BondiLook lerp(BondiLook? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// The style in use, for code without a context at hand (painters, corner
/// radii); pinned when the app builds, like the texts' language. Changing it
/// rebuilds the whole screen.
BondiLook look = BondiLook.rambla;

void pinSkin(Skin s) => look = BondiLook.forSkin(s);

/// A corner radius in the style in use.
BorderRadius rr(double r) => BorderRadius.circular(look.radius(r));

/// The chosen style, remembered on the phone.
class SkinPreference extends StateNotifier<Skin> {
  final bool persist;

  SkinPreference({this.persist = true}) : super(Skin.rambla) {
    if (persist) _load();
  }

  Future<void> _load() async {
    final v = await readPreference('estilo');
    final s = Skin.values.where((m) => m.name == v).firstOrNull;
    if (s != null && mounted) state = s;
  }

  void choose(Skin s) {
    state = s;
    if (persist) savePreference('estilo', s.name);
  }

  void pin(Skin s) => state = s;
}

final skinProvider = StateNotifierProvider<SkinPreference, Skin>(
  (_) => SkinPreference(),
);
