// The web demo's "play the day": with "Cielo" chosen, a button by the
// language plays the hours fast, so the page shows the sky going from day
// to night; with any other style it is not there.

import 'package:bondi_uy/ui/look_fade.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/theme/sky.dart';
import 'package:bondi_uy/ui/theme/theme_preference.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('with Cielo, the page plays the day and comes back', (
    tester,
  ) async {
    final a = await Harness.mount(
      tester,
      prefix: 'sky_day',
      demo: true,
      frame: false,
      skin: Skin.cielo,
      size: const Size(1100, 650),
    );
    await a.wait(const Duration(seconds: 1));
    final start = a.container.read(skyNowProvider);
    expect(find.byKey(const ValueKey('sky-reset')), findsNothing);
    await a.capture('start');

    await a.tap('sky-play');
    // Every light the day goes through, in order.
    final seen = <(Skin, Brightness)>{start};
    for (var i = 0; i < 160; i++) {
      await a.wait(const Duration(milliseconds: 200));
      seen.add(a.container.read(skyNowProvider));
    }
    expect(seen.any((s) => s.$2 == Brightness.dark), isTrue);
    expect(seen.any((s) => s.$2 == Brightness.light), isTrue);
    await a.tap('sky-play'); // pause
    final paused = a.container.read(skyOffsetProvider);
    await a.wait(const Duration(seconds: 1));
    expect(a.container.read(skyOffsetProvider), paused);
    await a.capture('later');

    await a.tap('sky-reset');
    await a.wait(const Duration(milliseconds: 400));
    expect(a.container.read(skyOffsetProvider), Duration.zero);
    expect(a.container.read(skyNowProvider), start);
    expect(find.byKey(const ValueKey('sky-reset')), findsNothing);
    await a.close();
  });

  testWidgets('a new sky fades in over the old one', (tester) async {
    final a = await Harness.mount(
      tester,
      prefix: 'sky_day_fade',
      demo: true,
      frame: false,
      skin: Skin.cielo,
      size: const Size(1100, 650),
    );
    await a.wait(const Duration(seconds: 1));
    final before = a.container.read(skyNowProvider);
    final old = find.descendant(
      of: find.byType(LookFade),
      matching: find.byType(RawImage),
    );
    expect(old, findsNothing);
    // Twelve hours later, the other light.
    a.container.read(skyOffsetProvider.notifier).state = const Duration(
      hours: 12,
    );
    await tester.pump();
    expect(a.container.read(skyNowProvider), isNot(before));
    expect(old, findsOneWidget, reason: 'the old screen, fading out');
    await a.wait(const Duration(milliseconds: 1300));
    expect(old, findsNothing);
    await a.close();
  });

  testWidgets('with another style there is no day to play', (tester) async {
    final a = await Harness.mount(
      tester,
      prefix: 'sky_day_none',
      demo: true,
      frame: false,
      size: const Size(1100, 650),
    );
    expect(find.byKey(const ValueKey('sky-play')), findsNothing);
    expect(find.byKey(const ValueKey('theme-toggle')), findsOneWidget);
    await a.close();
  });

  // A look the person picks answers at once: the fade felt slow on a phone.
  testWidgets('a style the person picks is a cut, not a fade', (tester) async {
    final a = await Harness.mount(
      tester,
      prefix: 'sky_day_cut',
      demo: true,
      frame: false,
      skin: Skin.cielo,
      size: const Size(1100, 650),
    );
    await a.wait(const Duration(seconds: 1));
    final old = find.descendant(
      of: find.byType(LookFade),
      matching: find.byType(RawImage),
    );
    a.container.read(skinProvider.notifier).pin(Skin.boleto);
    await tester.pump();
    expect(a.container.read(resolvedSkinProvider), Skin.boleto);
    expect(old, findsNothing);
    a.container.read(preferenceThemeProvider.notifier).pin(ThemeMode.dark);
    await tester.pump();
    expect(old, findsNothing);
    await a.close();
  });
}
