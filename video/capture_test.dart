// The frames of the product film (video/), taken from the real app: the
// headless harness of test/ui mounts BondiApp in demo mode and saves PNGs.
// Not part of `flutter test` (it lives outside test/):
//
//   flutter test video/capture_test.dart
//
// Writes video/assets/app/ (each for the light and the dark edition):
// tap-<mode>/NNN.png (the planning beat, 30 fps), styles/<skin>[-dark].png
// (the options screen in every style), a11y/<setting>-<mode>.png (the
// waiting step with each accessibility setting), settings-<mode>.png (the
// accessibility section of the settings), readme/ (docs/readme) and
// portfolio/ (the case study's phone shots, 1170 px wide).

import 'dart:io';

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/accessibility.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/ui/harness.dart';

const _out = 'video/assets/app';
const _ratio = 2.0;
const _frame = Duration(microseconds: 33333);
const _destination = 'demo-destination-plaza-independencia';

Future<Harness> _mount(
  WidgetTester tester, {
  Skin skin = Skin.rambla,
  bool dark = false,
  A11ySettings a11y = A11ySettings.standard,
  Size size = const Size(412, 892),
}) async {
  final a = await Harness.mount(
    tester,
    prefix: 'film',
    size: size,
    demo: true,
    language: Language.en,
    skin: skin,
    dark: dark,
    a11y: a11y,
  );
  await a.wait(const Duration(seconds: 2));
  return a;
}

Future<void> _toOptions(Harness a) async {
  await a.tap(_destination);
  await a.until(
    () =>
        a.phase is OptionsPhase &&
        (a.phase as OptionsPhase).status == OptionsStatus.ready,
    reason: 'options',
  );
  await a.wait(const Duration(milliseconds: 1500));
}

Future<void> _toWaiting(Harness a) async {
  await _toOptions(a);
  await a.tap('start-trip');
  await a.untilStep(1);
  await a.wait(const Duration(seconds: 2));
}

void main() {
  setUpAll(() => Directory(_out).createSync(recursive: true));

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('tap $mode: a destination, and its options', (tester) async {
      final a = await _mount(tester, dark: dark);
      var n = 0;
      Future<void> frame() async {
        await tester.pump(_frame);
        await a.capture(
          'tap',
          path: '$_out/tap-$mode/${(n++).toString().padLeft(3, '0')}.png',
          pixelRatio: _ratio,
        );
      }

      for (var i = 0; i < 12; i++) {
        await frame();
      }
      await tester.tap(find.byKey(const ValueKey(_destination)));
      for (var i = 0; i < 75; i++) {
        await frame();
      }
      expect(a.phase, isA<OptionsPhase>());
      await a.close();
    });
  }

  const families = [
    Skin.rambla,
    Skin.atardecer,
    Skin.bruma,
    Skin.pocitos,
    Skin.jacaranda,
    Skin.lluvia,
    Skin.boleto,
  ];
  for (final skin in families) {
    for (final dark in [false, true]) {
      final name = dark ? '${skin.name}-dark' : skin.name;
      testWidgets('style $name', (tester) async {
        final a = await _mount(tester, skin: skin, dark: dark);
        await _toOptions(a);
        await a.capture(
          name,
          path: '$_out/styles/$name.png',
          pixelRatio: _ratio,
        );
        await a.close();
      });
    }
  }

  // Each edition of the film (light, dark) in its own mode; high contrast in
  // the other one, so the change reads.
  final a11y = {
    'standard': (A11ySettings.standard, 1.0, false),
    'text': (const A11ySettings(bold: true), 2.0, false),
    'contrast': (const A11ySettings(highContrast: true), 1.0, true),
  };
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final MapEntry(key: name, value: (settings, scale, other))
        in a11y.entries) {
      testWidgets('a11y $name $mode', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final a = await _mount(tester, a11y: settings, dark: dark != other);
        await _toWaiting(a);
        await a.capture(
          name,
          path: '$_out/a11y/$name-$mode.png',
          pixelRatio: _ratio,
        );
        await a.close();
      });
    }
  }

  // The README pictures (docs/readme, made by video/readme.py).
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('readme $mode', (tester) async {
      final a = await _mount(tester, dark: dark);
      Future<void> shot(String name) => a.capture(
        name,
        path: '$_out/readme/$name-$mode.png',
        pixelRatio: _ratio,
      );
      await shot('home');
      await _toOptions(a);
      await shot('options');
      await a.tap('start-trip');
      await a.untilStep(1);
      await a.wait(const Duration(seconds: 2));
      await shot('waiting');
      await a.untilStep(2);
      await a.wait(const Duration(seconds: 3));
      // The stops left change often (time runs fast in the demo), and a new
      // figure slides up for 260 ms: wait until it is still.
      bool still() => find
          .descendant(
            of: find.byKey(const ValueKey('trip-figure')),
            matching: find.byType(SlideTransition),
          )
          .evaluate()
          .every(
            (e) => (e.widget as SlideTransition).position.value == Offset.zero,
          );
      for (var i = 0; i < 40 && !still(); i++) {
        await a.wait(const Duration(milliseconds: 50));
      }
      await a.wait(const Duration(milliseconds: 50));
      expect(still(), isTrue);
      await shot('ride');
      await a.close();
    });
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('settings $mode: the accessibility section', (tester) async {
      final a = await _mount(tester, dark: dark);
      await a.tap('button-settings');
      await a.wait(const Duration(milliseconds: 800));
      await tester.ensureVisible(find.byKey(const ValueKey('settings-a11y')));
      await a.wait(const Duration(milliseconds: 600));
      await a.capture(
        'settings',
        path: '$_out/settings-$mode.png',
        pixelRatio: _ratio,
      );
      await a.close();
    });
  }

  // The portfolio's phone shots: 1170 px wide, the lead one (the waiting
  // step, in a drawn phone) 2391 px tall and the others 2532.
  const wide = 1170 / 412;
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final (name, tall) in [('main', 2391), ('mobile', 2532)]) {
      testWidgets('portfolio $name $mode', (tester) async {
        final a = await _mount(
          tester,
          dark: dark,
          size: Size(412, tall / wide),
        );
        Future<void> shot(String step) => a.capture(
          step,
          path: '$_out/portfolio/$step-$mode.png',
          pixelRatio: wide,
        );
        if (name == 'mobile') {
          await shot('mobile');
          await _toOptions(a);
          await shot('options');
          await a.tap('start-trip');
          await a.untilStep(1);
          await a.untilStep(2);
          // Long enough for the "on the bus" notice to leave.
          await a.wait(const Duration(seconds: 7));
          bool still() => find
              .descendant(
                of: find.byKey(const ValueKey('trip-figure')),
                matching: find.byType(SlideTransition),
              )
              .evaluate()
              .every(
                (e) =>
                    (e.widget as SlideTransition).position.value == Offset.zero,
              );
          for (var i = 0; i < 40 && !still(); i++) {
            await a.wait(const Duration(milliseconds: 50));
          }
          await a.wait(const Duration(milliseconds: 50));
          await shot('ride');
        } else {
          await _toWaiting(a);
          await shot('main');
        }
        await a.close();
      });
    }
  }
}
