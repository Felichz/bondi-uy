// "Cielo" is Rambla, light by day and dark at night, by the clock in
// Montevideo.

import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/theme/sky.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Cielo is Rambla, light from 7:00 and dark from 19:00', () {
    (Skin, Brightness) at(int h, int m) => skyAt(DateTime(2026, 9, 28, h, m));
    const light = (Skin.rambla, Brightness.light);
    const dark = (Skin.rambla, Brightness.dark);
    expect(at(3, 0), dark);
    expect(at(6, 59), dark);
    expect(at(7, 0), light);
    expect(at(13, 0), light);
    expect(at(18, 59), light);
    expect(at(19, 0), dark);
    expect(at(23, 30), dark);
    // The same any day of the year.
    expect(skyAt(DateTime(2026, 6, 21, 18, 30)), light);
    expect(skyAt(DateTime(2026, 12, 21, 19, 30)), dark);
  });

  test('every sky family has a light and a dark sky', () {
    for (final s in Skin.values) {
      final light = Sky.of(s);
      if (light == null) continue;
      final dark = Sky.of(s, Brightness.dark)!;
      expect(BondiLook.forSkin(s).sky, same(light));
      expect(light.dark, isFalse, reason: s.name);
      expect(dark.dark, isTrue, reason: s.name);
      // The family keeps its letter in both lights.
      expect(dark.font, light.font, reason: s.name);
    }
  });
}
