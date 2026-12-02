// Settings, Accessibility: each setting changes the app at once, on top of
// what the phone asks for, and the earlier "get off" warning comes when the
// person asked for it (and only then).

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/accessibility.dart';
import 'package:bondi_uy/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Future<void> _flip(Harness a, String key) async {
  await a.tester.ensureVisible(find.byKey(ValueKey(key)));
  await a.wait(const Duration(milliseconds: 300));
  await a.tap(key);
  await a.wait(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('each accessibility setting changes the app at once', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final a = await Harness.mount(tester, prefix: 'a11y_settings');
    BuildContext app() =>
        tester.element(find.byKey(const ValueKey('search-destination')));
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    // A heading of its own, before the styles.
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Accesibilidad').first)
          .hasFlag(SemanticsFlag.isHeader),
      isTrue,
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('settings-a11y'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('skin-cielo'))).dy),
    );
    await a.capture('section');

    // Text size: on top of the phone's.
    await _flip(a, 'a11y-text-larger');
    expect(a.container.read(a11yProvider).textSize, TextSize.larger);
    expect(MediaQuery.textScalerOf(app()).scale(10), closeTo(13, 0.01));
    // Never past twice a size, whatever the phone adds.
    expect(const BoostedTextScaler(TextScaler.linear(1.8), 1.3).scale(10), 20);
    expect(
      const BoostedTextScaler(TextScaler.linear(2.4), 1.3).scale(10),
      24,
      reason: 'what the phone asks for is never taken away',
    );

    // A switch says its name, what it does, and whether it is on.
    final bold = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'^Texto en negrita\.')),
    );
    expect(bold.hasFlag(SemanticsFlag.hasToggledState), isTrue);
    expect(bold.hasFlag(SemanticsFlag.isToggled), isFalse);
    await _flip(a, 'a11y-bold');
    expect(MediaQuery.boldTextOf(app()), isTrue);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(RegExp(r'^Texto en negrita\.')))
          .hasFlag(SemanticsFlag.isToggled),
      isTrue,
    );

    await _flip(a, 'a11y-contrast');
    expect(highContrastInk, isTrue);
    final c = BondiColors.of(app());
    for (final g in c.grounds) {
      expect(contrastRatio(c.textFaint, g), greaterThanOrEqualTo(7));
    }

    await _flip(a, 'a11y-motion');
    expect(MediaQuery.disableAnimationsOf(app()), isTrue);

    await _flip(a, 'a11y-vibrate');
    expect(a.container.read(a11yProvider).vibrate, isFalse);

    await _flip(a, 'a11y-warn-3');
    expect(a.container.read(a11yProvider).warnStops, 3);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('3 paradas antes'))
          .hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
    // The sheet, in larger bold text with high contrast.
    await tester.ensureVisible(find.byKey(const ValueKey('settings-a11y')));
    await a.wait(const Duration(milliseconds: 300));
    await a.capture('all_on');
    expect(
      await androidTapTargetGuideline.evaluate(tester),
      isA<Evaluation>().having((e) => e.passed, 'passed', isTrue),
    );
    pinContrast(false);
    await a.close();
    semantics.dispose();
  });

  testWidgets('the desktop demo starts with large text, the phone does not', (
    tester,
  ) async {
    // In the desktop demo the phone is scaled down to fit the window.
    final a = await Harness.mount(
      tester,
      prefix: 'a11y_desktop_text',
      demo: true,
      frame: false,
      size: const Size(1100, 650),
    );
    double scaleOf() => MediaQuery.textScalerOf(
      tester.element(find.byKey(const ValueKey('search-destination'))),
    ).scale(10);
    expect(scaleOf(), closeTo(11.5, 0.01));
    // A size the person picks is kept, there too.
    await a.tap('button-settings');
    await a.wait(const Duration(milliseconds: 600));
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Grande').first)
          .hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
    await _flip(a, 'a11y-text-phone');
    expect(a.container.read(a11yProvider).textSize, TextSize.phone);
    expect(scaleOf(), closeTo(10, 0.01));
    await a.close();
  });

  testWidgets('on a phone the text starts at the size of the phone', (
    tester,
  ) async {
    final a = await Harness.mount(tester, prefix: 'a11y_phone_text');
    expect(
      MediaQuery.textScalerOf(
        tester.element(find.byKey(const ValueKey('search-destination'))),
      ).scale(10),
      closeTo(10, 0.01),
    );
    await a.close();
  });

  for (final warn in [1, 3]) {
    testWidgets('warned $warn stop${warn == 1 ? '' : 's'} before', (
      tester,
    ) async {
      final a = await Harness.mount(
        tester,
        prefix: 'a11y_warn_$warn',
        a11y: A11ySettings(warnStops: warn),
      );
      await a.tap('search-destination');
      await tester.enterText(
        find.byKey(const ValueKey('field-destination')),
        'plaza',
      );
      await a.wait(const Duration(milliseconds: 600));
      await a.tap('suggestion-plaza-independencia');
      await a.until(
        () =>
            a.phase is OptionsPhase &&
            (a.phase as OptionsPhase).status == OptionsStatus.ready,
      );
      await a.tap('start-trip');
      await a.untilStep(2);
      final early = find.byKey(const ValueKey('notice-getOffIn'));
      final last = find.byKey(const ValueKey('notice-getOffAtNext'));
      var earlySeen = false;
      String? said;
      await a.until(
        () {
          if (early.evaluate().isNotEmpty && !earlySeen) {
            earlySeen = true;
            said =
                tester
                    .widgetList<Text>(
                      find.descendant(of: early, matching: find.byType(Text)),
                    )
                    .first
                    .data;
          }
          return last.evaluate().isNotEmpty;
        },
        max: const Duration(minutes: 6),
        step: const Duration(milliseconds: 300),
      );
      if (warn == 1) {
        expect(earlySeen, isFalse, reason: 'only the usual one');
      } else {
        expect(earlySeen, isTrue);
        expect(said, matches(RegExp(r'^Te bajás en [23] paradas$')));
      }
      await a.close();
    });
  }
}
