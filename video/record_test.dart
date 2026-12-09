// The product film's footage: the real app in demo mode, recorded at 60 fps
// as continuous takes (no stills stitched together, so nothing jumps).
// Not part of `flutter test` (it lives outside test/). The film itself is
// Médano Labs' and lives in its KB (ops/clips-medano/bondiuy-film/, NOTAS.md);
// the takes go to that run's tomas/ folder:
//
//   flutter test video/record_test.dart --dart-define=TOMAS=M:/trabajo/clips/bondiuy-film-2026-12-06/tomas
//
// --dart-define=IDIOMA=es records the app in Spanish (folders end in -es).
// Writes <TOMAS>/<take>-<mode>/NNNN.png and <TOMAS>/<take>-<mode>.json (the
// frame of each event, and what a screen reader says on each step, so the
// film can follow the app). The KB's encode.sh turns each take into an mp4.
//
// Takes (each for the light and the dark edition):
//   plan    home, the search (Tres Cruces typed, the suggestion picked), the options (they disagree:
//           one arrives sooner, the other walks less, so the app puts a
//           button for each reason to choose; one tap on each), then the
//           whole trip sped up (walk, wait, ride, walk, arrival)
//   styles  those options in each of the seven styles, then the other mode
//   access  Settings, Accessibility: larger text, bold and high contrast
//           turned on one by one, then the options as they look with them
//   map     a still of the map alone (no panels), wide, with the trip's route

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/theme/theme_preference.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/ui/harness.dart';

const _out = String.fromEnvironment('TOMAS');
const _idioma = String.fromEnvironment('IDIOMA', defaultValue: 'en');
const _language = _idioma == 'es' ? Language.es : Language.en;
const _sfx = _idioma == 'es' ? '-es' : '';
const _ratio = 2.0;
const _fps = 60;
const _frame = Duration(microseconds: 1000000 ~/ _fps);

/// Records frames of [a] into [dir], one per 1/60 s of film.
class _Take {
  _Take(this.a, this.dir) {
    final d = Directory(dir);
    if (d.existsSync()) d.deleteSync(recursive: true);
    d.createSync(recursive: true);
  }

  final Harness a;
  final String dir;
  final events = <String, Object>{};
  var n = 0;

  /// How much app time one film frame holds (1: real time). [frames]
  /// eases toward [target], so a speed-up never jumps.
  var rate = 1.0;
  var target = 1.0;

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await one();
    }
  }

  Future<void> one() async {
    rate += (target - rate) * 0.06;
    if ((target - rate).abs() < 0.01) rate = target;
    await a.wait(
      Duration(microseconds: (_frame.inMicroseconds * rate).round()),
      step: _frame,
    );
    await a.capture(
      'take',
      path: '$dir/${(n++).toString().padLeft(4, '0')}.png',
      pixelRatio: _ratio,
    );
  }

  Future<void> seconds(double s) => frames((s * _fps).round());

  void mark(String name, [Object? value]) => events[name] = value ?? n;

  void save() => File(
    '$dir.json',
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(events));
}

Future<Harness> _mount(WidgetTester tester, bool dark) async {
  final a = await Harness.mount(
    tester,
    prefix: 'take',
    demo: true,
    language: _language,
    dark: dark,
  );
  await a.wait(const Duration(seconds: 2));
  return a;
}

bool _ready(Harness a) =>
    a.phase is OptionsPhase &&
    (a.phase as OptionsPhase).status == OptionsStatus.ready;

/// Every take goes to the same place: the film follows one trip.
const _place = 'demo-destination-tres-cruces';

Future<void> _toOptions(Harness a) async {
  await a.tap(_place);
  await a.until(() => _ready(a), reason: 'options');
  await a.wait(const Duration(milliseconds: 1500));
}

void main() {
  if (_out.isEmpty) {
    throw StateError(
      'where do the takes go? --dart-define=TOMAS=<folder> (see the header)',
    );
  }
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    final own = dark ? ThemeMode.dark : ThemeMode.light;
    final other = dark ? ThemeMode.light : ThemeMode.dark;

    testWidgets('plan $mode', (tester) async {
      final semantics = tester.ensureSemantics();
      final a = await _mount(tester, dark);
      final t = _Take(a, '$_out/plan-$mode$_sfx');
      await t.seconds(3.0);
      // The search, as a person does it: open it, type the place letter by
      // letter, wait for the suggestions, pick one.
      t.mark('search');
      await tester.tap(find.byKey(const ValueKey('search-destination')));
      await t.seconds(0.8);
      t.mark('type');
      const typed = 'Tres Cruces';
      for (var i = 1; i <= typed.length; i++) {
        await tester.enterText(
          find.byKey(const ValueKey('field-destination')),
          typed.substring(0, i),
        );
        await t.frames(typed[i - 1] == ' ' ? 9 : 6);
      }
      await t.seconds(1.1);
      t.mark('tap');
      await tester.tap(find.byKey(const ValueKey('suggestion-tres-cruces')));
      while (!_ready(a)) {
        await t.one();
      }
      t.mark('options');
      // Long enough to read the search time, then the card top to bottom
      // (the film walks the eye through it).
      await t.seconds(9.5);
      // The two reasons to choose, one tap on each; back on the recommended.
      for (final k in ['choice-lessWalking', 'choice-arrivesFirst']) {
        t.mark(k);
        await tester.tap(find.byKey(ValueKey(k)));
        await t.seconds(2.2);
      }
      t.mark('start');
      await tester.tap(find.byKey(const ValueKey('start-trip')));
      await t.seconds(1.0);
      // The whole trip, sped up: each step at its own pace (the bus ride is
      // long), the rate easing from one to the next.
      var step = -1;
      var said = '';
      final saids = <List<Object>>[];
      while (true) {
        final f = a.phase as TripPhase;
        if (f.status == TripStatus.completed) break;
        if (f.currentStep != step) {
          step = f.currentStep;
          t.mark('step-$step');
          t.target = switch (f.currentLeg) {
            BusLeg() => 4.0,
            WaitLeg() => 2.2,
            _ => 2.6,
          };
        }
        await t.one();
        // What a screen reader says (the step's heading), when it changes.
        final heading = find.bySemanticsLabel(
          RegExp(r'(Step|Paso) \d (of|de) \d'),
        );
        final now =
            heading.evaluate().isEmpty
                ? ''
                : tester.getSemantics(heading.first).label;
        if (now != said) {
          said = now;
          saids.add([t.n, now]);
        }
      }
      t.mark('said', saids);
      t.mark('arrived');
      t.target = 1.0;
      await t.seconds(2.6);
      t.mark('end');
      t.save();
      await a.close();
      semantics.dispose();
    });

    testWidgets('styles $mode', (tester) async {
      final a = await _mount(tester, dark);
      await _toOptions(a);
      final t = _Take(a, '$_out/styles-$mode$_sfx');
      final skins = a.container.read(skinProvider.notifier);
      final theme = a.container.read(preferenceThemeProvider.notifier);
      t.mark('style-0-rambla');
      await t.seconds(1.3);
      var i = 1;
      for (final s in [
        Skin.atardecer,
        Skin.bruma,
        Skin.pocitos,
        Skin.jacaranda,
        Skin.lluvia,
        Skin.boleto,
      ]) {
        t.mark('style-${i++}-${s.name}');
        skins.pin(s);
        await t.seconds(1.3);
      }
      // The same style in the other mode.
      t.mark('style-${i++}-boleto-other');
      theme.pin(other);
      await t.seconds(2.2);
      t.mark('end');
      t.save();
      theme.pin(own);
      await a.close();
    });

    testWidgets('access $mode', (tester) async {
      final a = await _mount(tester, dark);
      await _toOptions(a);
      final t = _Take(a, '$_out/access-$mode$_sfx');
      await t.seconds(0.6);
      t.mark('open');
      await tester.tap(find.byKey(const ValueKey('options-preference')));
      await t.seconds(1.3);
      // Down to the Accessibility section, the way the sheet scrolls.
      t.mark('scroll');
      Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('settings-a11y'))),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeInOutCubic,
        alignment: 0.03,
      );
      await t.seconds(1.6);
      for (final k in ['a11y-text-larger', 'a11y-bold', 'a11y-contrast']) {
        t.mark(k);
        await tester.tap(find.byKey(ValueKey(k)));
        await t.seconds(1.7);
      }
      t.mark('close');
      // The close button has scrolled away: the sheet goes down as it does
      // with the button or the back gesture.
      Navigator.of(
        tester.element(find.byKey(const ValueKey('settings'))),
      ).pop();
      await t.seconds(3.0);
      t.mark('end');
      t.save();
      await a.close();
    });
  }

  // The map alone, wide, for the film's background: the options' camera
  // (the whole route), without the panels over it.
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('map $mode', (tester) async {
      final a = await Harness.mount(
        tester,
        prefix: 'take',
        demo: true,
        language: Language.en,
        dark: dark,
        size: const Size(1280, 800),
      );
      await a.wait(const Duration(seconds: 2));
      await a.tap(_place);
      await a.until(() => _ready(a), reason: 'options');
      await a.wait(const Duration(seconds: 3));
      final map = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('map-layer')),
      );
      await tester.runAsync(() async {
        final img = await map.toImage(pixelRatio: 2.0);
        final png = await img.toByteData(format: ImageByteFormat.png);
        File('$_out/map-$mode.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      await a.close();
    });
  }
}
