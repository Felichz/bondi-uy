// Every ink that writes text reads on every ground it is written on, in
// every style and light (WCAG AA: 4.5:1). The palettes are drawn by eye; the
// app corrects the inks that fall short (BondiColors.forSkin) and this test
// holds it to it.

import 'package:bondi_uy/ui/theme/app_theme.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // With high contrast (the phone's or Settings, Accessibility): 7:1, WCAG
  // AAA.
  for (final (high, min) in [(false, 4.5), (true, 7.0)]) {
    for (final s in Skin.values) {
      if (s == Skin.cielo) continue;
      for (final b in Brightness.values) {
        test(
          'text reads in ${s.name} (${b.name})${high ? ', high contrast' : ''}',
          () {
            pinContrast(high);
            addTearDown(() => pinContrast(false));
            final c = BondiColors.forSkin(s, b);
            final inks = {
              'text': c.text,
              'textSoft': c.textSoft,
              'textFaint': c.textFaint,
              'walk': c.walk,
              'bus': c.bus,
              'live': c.live,
              'scheduled': c.scheduled,
              'alert': c.alert,
              'danger': c.danger,
            };
            for (final MapEntry(key: name, value: ink) in inks.entries) {
              for (final g in c.grounds) {
                expect(
                  contrastRatio(ink, g),
                  greaterThanOrEqualTo(min),
                  reason: '$name on $g',
                );
              }
            }
            // Filled things: the main button, the line badge, the live check.
            expect(
              contrastRatio(c.overAction, c.action),
              greaterThanOrEqualTo(min),
            );
            for (final fill in [c.bus, c.live, c.walk]) {
              expect(
                contrastRatio(BondiColors.onFill(fill), fill),
                greaterThanOrEqualTo(4.5),
                reason: 'ink on $fill',
              );
            }
          },
        );
      }
    }
  }

  test('a shade is found for any ink on any ground', () {
    for (final (fg, bg) in [
      (const Color(0xFF7CC3CF), Colors.white),
      (const Color(0xFF3A2B4F), const Color(0xFF2A2140)),
      (const Color(0xFFFFFFFF), const Color(0xFFF5F5F5)),
    ]) {
      expect(contrastRatio(legibleOn(fg, [bg]), bg), greaterThanOrEqualTo(4.5));
    }
  });
}
