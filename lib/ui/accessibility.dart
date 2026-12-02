// The app's own accessibility settings, on top of the phone's. The phone
// already gives a text size, bold text, high contrast and "remove
// animations"; these add to them (never take away: what the phone asks for
// stays), and they add what a phone has no setting for: how the trip's
// alerts reach you (vibration, and how many stops before yours you are told
// to get ready). docs/accesibilidad.md has the why of each one.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'platform/storage.dart';

/// How much larger than the phone's size the text is drawn.
enum TextSize {
  phone(1.0),
  large(1.15),
  larger(1.3);

  final double factor;
  const TextSize(this.factor);
}

@immutable
class A11ySettings {
  /// Null until the person picks one: then it depends on where the app runs
  /// ([textSizeIn]).
  final TextSize? textSize;
  final bool bold;
  final bool highContrast;
  final bool reduceMotion;
  final bool vibrate;

  /// How many stops before yours the app tells you to get off: 1 is the
  /// stop right before (always given); 2 or 3 add an earlier one.
  final int warnStops;

  const A11ySettings({
    this.textSize,
    this.bold = false,
    this.highContrast = false,
    this.reduceMotion = false,
    this.vibrate = true,
    this.warnStops = 1,
  });

  static const standard = A11ySettings();

  /// The size in use. Unchosen, it is the phone's, except in the desktop
  /// demo: there the phone is drawn inside a frame scaled down to fit the
  /// window, and its letters came out small, so it starts one step up.
  TextSize textSizeIn({required bool framed}) =>
      textSize ?? (framed ? TextSize.large : TextSize.phone);

  A11ySettings copyWith({
    TextSize? textSize,
    bool? bold,
    bool? highContrast,
    bool? reduceMotion,
    bool? vibrate,
    int? warnStops,
  }) => A11ySettings(
    textSize: textSize ?? this.textSize,
    bold: bold ?? this.bold,
    highContrast: highContrast ?? this.highContrast,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    vibrate: vibrate ?? this.vibrate,
    warnStops: warnStops ?? this.warnStops,
  );

  @override
  bool operator ==(Object other) =>
      other is A11ySettings &&
      other.textSize == textSize &&
      other.bold == bold &&
      other.highContrast == highContrast &&
      other.reduceMotion == reduceMotion &&
      other.vibrate == vibrate &&
      other.warnStops == warnStops;

  @override
  int get hashCode => Object.hash(
    textSize,
    bold,
    highContrast,
    reduceMotion,
    vibrate,
    warnStops,
  );
}

/// The settings, remembered on the phone.
class A11yPreference extends StateNotifier<A11ySettings> {
  final bool persist;

  A11yPreference({
    A11ySettings initial = A11ySettings.standard,
    this.persist = true,
  }) : super(initial) {
    if (persist) _load();
  }

  static const _keys = (
    textSize: 'a11y-texto',
    bold: 'a11y-negrita',
    highContrast: 'a11y-contraste',
    reduceMotion: 'a11y-movimiento',
    vibrate: 'a11y-vibrar',
    warnStops: 'a11y-aviso-paradas',
  );

  Future<void> _load() async {
    bool? flag(String? v) => v == null ? null : v == 'true';
    final size = await readPreference(_keys.textSize);
    final warn = int.tryParse(await readPreference(_keys.warnStops) ?? '');
    final loaded = A11ySettings(
      textSize: TextSize.values.where((s) => s.name == size).firstOrNull,
      bold: flag(await readPreference(_keys.bold)) ?? false,
      highContrast: flag(await readPreference(_keys.highContrast)) ?? false,
      reduceMotion: flag(await readPreference(_keys.reduceMotion)) ?? false,
      vibrate: flag(await readPreference(_keys.vibrate)) ?? true,
      warnStops: warn != null && warn >= 1 && warn <= 3 ? warn : 1,
    );
    if (mounted && loaded != state) state = loaded;
  }

  void _set(A11ySettings s) {
    state = s;
    if (!persist) return;
    if (s.textSize case final size?) {
      savePreference(_keys.textSize, size.name);
    }
    savePreference(_keys.bold, '${s.bold}');
    savePreference(_keys.highContrast, '${s.highContrast}');
    savePreference(_keys.reduceMotion, '${s.reduceMotion}');
    savePreference(_keys.vibrate, '${s.vibrate}');
    savePreference(_keys.warnStops, '${s.warnStops}');
  }

  void textSize(TextSize v) => _set(state.copyWith(textSize: v));
  void bold(bool v) => _set(state.copyWith(bold: v));
  void highContrast(bool v) => _set(state.copyWith(highContrast: v));
  void reduceMotion(bool v) => _set(state.copyWith(reduceMotion: v));
  void vibrate(bool v) => _set(state.copyWith(vibrate: v));
  void warnStops(int v) => _set(state.copyWith(warnStops: v.clamp(1, 3)));

  void pin(A11ySettings s) => state = s;
}

final a11yProvider = StateNotifierProvider<A11yPreference, A11ySettings>(
  (_) => A11yPreference(),
);

/// The phone's text size times [factor], never past 200 % of a size (the
/// largest Android 14 offers, and the one every screen is tested at: past it
/// the layouts were not made to hold).
class BoostedTextScaler extends TextScaler {
  final TextScaler base;
  final double factor;
  const BoostedTextScaler(this.base, this.factor);

  @override
  double scale(double fontSize) => math.max(
    base.scale(fontSize),
    math.min(base.scale(fontSize) * factor, fontSize * 2),
  );

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is BoostedTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// Applies the settings to everything under it, on top of the phone's.
class A11yScope extends ConsumerWidget {
  final Widget child;
  const A11yScope({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(a11yProvider);
    final mq = MediaQuery.of(context);
    final size = a.textSizeIn(framed: DesktopFrame.of(context));
    return MediaQuery(
      data: mq.copyWith(
        textScaler:
            size == TextSize.phone
                ? mq.textScaler
                : BoostedTextScaler(mq.textScaler, size.factor),
        boldText: mq.boldText || a.bold,
        highContrast: mq.highContrast || a.highContrast,
        disableAnimations: mq.disableAnimations || a.reduceMotion,
      ),
      child: child,
    );
  }
}

/// Marks the app as drawn inside the desktop demo's phone frame (set by
/// WebFrame), where the phone is scaled down to fit the window.
class DesktopFrame extends InheritedWidget {
  const DesktopFrame({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopFrame>() != null;

  @override
  bool updateShouldNotify(DesktopFrame oldWidget) => false;
}
