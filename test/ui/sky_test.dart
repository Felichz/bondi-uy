// "Cielo" picks the sky by the hour of the sun in Montevideo. The sun times
// are checked against the published ones (UTC−3), within a few minutes.

import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/theme/sky.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _hm(double minutes) =>
    '${minutes ~/ 60}:${(minutes % 60).round().toString().padLeft(2, '0')}';

void main() {
  test('the sun in Montevideo rises and sets when it does', () {
    // Solar noon is about 12:44 (longitude 56.2° W, clock at 45° W); the day
    // lasts ~14 h 24 min at the summer solstice and ~9 h 54 min in winter.
    final (riseDec, setDec) = sunMinutes(DateTime(2026, 12, 21));
    final (riseJun, setJun) = sunMinutes(DateTime(2026, 6, 21));
    expect(riseDec, closeTo(5 * 60 + 31, 8), reason: _hm(riseDec));
    expect(setDec, closeTo(19 * 60 + 55, 8), reason: _hm(setDec));
    expect(riseJun, closeTo(7 * 60 + 48, 8), reason: _hm(riseJun));
    expect(setJun, closeTo(17 * 60 + 43, 8), reason: _hm(setJun));
  });

  test('each hour of a September day has its sky and its light', () {
    (Skin, Brightness) at(int h, int m) => skyAt(DateTime(2026, 9, 28, h, m));
    // Sunrise is near 6:50 and sunset near 18:55.
    expect(at(3, 0), (Skin.pocitos, Brightness.dark), reason: 'Noche');
    expect(at(5, 45), (Skin.bruma, Brightness.dark), reason: 'Madrugada');
    expect(at(7, 30), (Skin.bruma, Brightness.light));
    expect(at(13, 0), (Skin.pocitos, Brightness.light));
    expect(at(18, 15), (Skin.atardecer, Brightness.light));
    expect(at(19, 45), (Skin.atardecer, Brightness.dark), reason: 'Crepúsculo');
    expect(at(22, 0), (Skin.pocitos, Brightness.dark));
  });

  test('in November the day is the jacarandas', () {
    expect(skyAt(DateTime(2026, 11, 12, 13)), (
      Skin.jacaranda,
      Brightness.light,
    ));
    expect(skyAt(DateTime(2026, 11, 12, 23)), (Skin.pocitos, Brightness.dark));
  });

  test('near a change of sky the light drifts, the same on both sides', () {
    final day = DateTime(2026, 9, 28);
    final phases = skyPhases(day);
    DateTime at(double minute) =>
        day.add(Duration(milliseconds: (minute * 60000).round()));
    // Midday and midnight are far from any change.
    expect(skyDriftAt(at(13 * 60)), isNull);
    expect(skyDriftAt(at(1 * 60)), isNull);
    for (var k = 1; k < phases.length; k++) {
      final change = phases[k].$1;
      final before = skyDriftAt(at(change - 0.01))!;
      final after = skyDriftAt(at(change + 0.01))!;
      // Just before, half of the coming sky; just after, half of the one
      // gone: the same mix.
      expect(before.$1, phases[k].$2);
      expect(after.$1, phases[k - 1].$2);
      expect(before.$2, closeTo(0.5, 0.01));
      expect(after.$2, closeTo(0.5, 0.01));
      expect(skyAt(at(change - 0.5)), phases[k - 1].$2);
      // It starts and ends at nothing.
      expect(skyDriftAt(at(change - 20))!.$2, closeTo(0.5 / 3, 0.01));
      // Half an hour after, the sky gone is gone (Crepúsculo lasts an
      // hour: by then the night is coming in).
      final late = skyDriftAt(at(change + skyDriftMinutes + 0.5));
      expect(late?.$1, isNot(phases[k - 1].$2));
    }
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
