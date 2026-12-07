// The ⚙ sheet: the style and the mode change the app behind it at once (the
// person sees what they chose), and choosing a style changes more than the
// colors: the letters, the corners and the icons. No choice closes the sheet;
// holding a style down fades it away and shows the app in that style.

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/texts/language_preference.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:bondi_uy/ui/map/scene_painter.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/theme/sky.dart';
import 'package:bondi_uy/ui/theme/theme_preference.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

BondiLook _lookOnScreen(WidgetTester tester) => BondiLook.of(
  tester.element(find.byKey(const ValueKey('search-destination'))),
);

/// Brings a style's choice into view in the settings sheet and taps it.
Future<void> _choose(Harness a, String id) async {
  await a.tester.ensureVisible(find.byKey(ValueKey('skin-$id')));
  await a.wait(const Duration(milliseconds: 300));
  await a.tap('skin-$id');
}

void main() {
  testWidgets('choosing Boleto changes the letters, corners and icons', (
    tester,
  ) async {
    final a = await Harness.mount(tester, prefix: 'settings');
    expect(_lookOnScreen(tester).skin, Skin.rambla);

    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
    await a.capture('rambla');

    await _choose(a, 'boleto');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.container.read(skinProvider), Skin.boleto);
    // The app behind the sheet is already in Boleto, and the sheet stays
    // open (it is rebuilt in the new style) so the person sees the change.
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
    final l = _lookOnScreen(tester);
    expect(l.printed, isTrue);
    expect(look.printed, isTrue, reason: 'the painters follow the style');
    expect(rr(26), BorderRadius.circular(5), reason: 'cut-paper corners');
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('search-destination'))),
      ).textTheme.headlineMedium!.fontFamily,
      'Barlow Condensed',
    );
    await a.capture('boleto');

    // Night, from the same sheet.
    await a.tester.ensureVisible(find.byKey(const ValueKey('mode-dark')));
    await a.wait(const Duration(milliseconds: 300));
    await a.tap('mode-dark');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.container.read(preferenceThemeProvider), ThemeMode.dark);
    await a.capture('boleto_dark');

    // And back.
    await _choose(a, 'rambla');
    await a.wait(const Duration(milliseconds: 600));
    expect(_lookOnScreen(tester).printed, isFalse);
    expect(rr(26), BorderRadius.circular(26));
    await a.close();
  });

  testWidgets('a new style or mode redraws the screen without starting over', (
    tester,
  ) async {
    // It used to remount the whole screen: the map started over, the bus
    // faded in again and its balloon was gone for half a second.
    final a = await Harness.mount(tester, prefix: 'settings', demo: true);
    await a.wait(const Duration(seconds: 2));
    await a.tap('demo-destination-plaza-independencia');
    await a.until(
      () =>
          a.phase is OptionsPhase &&
          (a.phase as OptionsPhase).status == OptionsStatus.ready,
      reason: 'options',
    );
    await a.wait(const Duration(seconds: 1));
    final map = tester.state(find.byKey(const ValueKey('map')));
    // The bus's balloon (its minutes change as it comes).
    bool busBalloon() =>
        SceneDrawer.last!.balloonsPlaced.any((g) => g.startsWith('Llega en'));
    expect(busBalloon(), isTrue);
    final count = SceneDrawer.last!.balloonsPlaced.length;
    final skins = a.container.read(skinProvider.notifier);
    final theme = a.container.read(preferenceThemeProvider.notifier);
    for (final change in <void Function()>[
      () => skins.pin(Skin.atardecer),
      () => theme.pin(ThemeMode.dark),
      () => skins.pin(Skin.boleto),
    ]) {
      change();
      for (var i = 0; i < 30; i++) {
        await a.wait(
          const Duration(milliseconds: 16),
          step: const Duration(milliseconds: 16),
        );
        expect(busBalloon(), isTrue, reason: 'frame $i');
        expect(SceneDrawer.last!.balloonsPlaced, hasLength(count));
      }
      expect(tester.state(find.byKey(const ValueKey('map'))), same(map));
    }
    await a.close();
  });

  testWidgets('the style stays while planning a trip', (tester) async {
    final a = await Harness.mount(tester, prefix: 'settings_trip');
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    await _choose(a, 'boleto');
    await a.wait(const Duration(milliseconds: 400));
    // Close the sheet and plan a trip: the options are cut like a ticket.
    await tester.tapAt(const Offset(200, 40));
    await a.wait(const Duration(milliseconds: 600));
    await a.searchSquare();
    expect(a.phase, isA<OptionsPhase>());
    expect(look.printed, isTrue);
    expect(find.text('RECOMENDADO'), findsOneWidget);
    await a.close();
  });

  testWidgets('"Cielo" is Rambla, light until 19:00 and dark after', (
    tester,
  ) async {
    // The simulated clock says 18:00 on September 28.
    final a = await Harness.mount(tester, prefix: 'settings_cielo');
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    await _choose(a, 'cielo');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.container.read(skinProvider), Skin.cielo);
    expect(a.container.read(resolvedSkinProvider), Skin.rambla);
    expect(a.container.read(resolvedModeProvider), ThemeMode.light);
    expect(_lookOnScreen(tester).sky, isNull);
    expect(find.byKey(const ValueKey('sky-band')), findsNothing);
    // It brings its own light: no light-or-dark choice.
    expect(find.byKey(const ValueKey('mode-dark')), findsNothing);
    await a.capture('cielo');
    // An hour later, 19:00: the night.
    a.container.read(skyOffsetProvider.notifier).state = const Duration(
      hours: 1,
    );
    await a.wait(const Duration(milliseconds: 1300));
    expect(a.container.read(resolvedSkinProvider), Skin.rambla);
    expect(a.container.read(resolvedModeProvider), ThemeMode.dark);
    await a.capture('cielo_night');
    await a.close();
  });

  testWidgets('light on the left, dark on the right: a tap picks both', (
    tester,
  ) async {
    final a = await Harness.mount(tester, prefix: 'settings_families');
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    // Each family's dark sits right of its light, on the same row.
    for (final f in ['rambla', 'boleto', 'atardecer', 'lluvia']) {
      final light = tester.getTopLeft(find.byKey(ValueKey('skin-$f')));
      final dark = tester.getTopLeft(find.byKey(ValueKey('skin-$f-dark')));
      expect(dark.dy, light.dy, reason: f);
      expect(dark.dx, greaterThan(light.dx), reason: f);
    }
    await a.capture('grid');

    await _choose(a, 'atardecer-dark');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.container.read(skinProvider), Skin.atardecer);
    expect(a.container.read(preferenceThemeProvider), ThemeMode.dark);
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('search-destination'))),
      ).brightness,
      Brightness.dark,
    );
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
    await a.capture('crepusculo');

    await _choose(a, 'atardecer');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.container.read(preferenceThemeProvider), ThemeMode.light);
    await a.close();
  });

  testWidgets('choosing what to favor keeps the sheet open', (tester) async {
    final a = await Harness.mount(tester, prefix: 'settings_preference');
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    await a.tap('preference-arriveSooner');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.controller.state.preference, TripPreference.arriveSooner);
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
    await a.close();
  });

  testWidgets('holding a style down shows the app in it until released', (
    tester,
  ) async {
    final a = await Harness.mount(tester, prefix: 'settings_preview');
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    expect(find.text(tx.skinPreviewHint), findsOneWidget);
    final card = find.byKey(const ValueKey('skin-boleto-dark'));
    await tester.ensureVisible(card);
    await a.wait(const Duration(milliseconds: 300));

    final finger = await tester.startGesture(tester.getCenter(card));
    await a.wait(const Duration(milliseconds: 900));
    expect(a.container.read(skinPreviewProvider), (
      Skin.boleto,
      Brightness.dark,
    ));
    expect(_lookOnScreen(tester).skin, Skin.boleto);
    expect(a.container.read(resolvedModeProvider), ThemeMode.dark);
    double opacity() =>
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const ValueKey('settings-sheet')),
            )
            .opacity;
    expect(opacity(), 0, reason: 'the sheet fades away');
    await a.capture('held');

    await finger.up();
    await a.wait(const Duration(milliseconds: 600));
    // Back as it was: nothing was chosen.
    expect(a.container.read(skinPreviewProvider), isNull);
    expect(a.container.read(skinProvider), Skin.rambla);
    expect(_lookOnScreen(tester).skin, Skin.rambla);
    expect(a.container.read(resolvedModeProvider), ThemeMode.light);
    expect(opacity(), 1);
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
    await a.close();
  });

  testWidgets('the language is chosen in the sheet', (tester) async {
    final a = await Harness.mount(tester, prefix: 'settings_language');
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    final english = find.byKey(const ValueKey('language-en'));
    await tester.ensureVisible(english);
    await a.wait(const Duration(milliseconds: 300));
    await a.tap('language-en');
    await a.wait(const Duration(milliseconds: 600));
    expect(a.container.read(languageProvider), Language.en);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Where to?'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
    await a.tap('language-es');
    await a.wait(const Duration(milliseconds: 600));
    expect(find.text('Ajustes'), findsOneWidget);
    await a.close();
  });
}
