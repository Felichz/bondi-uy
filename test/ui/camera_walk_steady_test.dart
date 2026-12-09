// Walking, the camera follows the user at an even pace: it does not stand
// still between GPS readings and then jump at each one. That stepping, a few
// pixels thirteen times a second, read as a low frame rate (the product film,
// getting off the bus and walking on, 2026-12-09).

import 'dart:math' as math;

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/contract/model.dart';
import 'package:bondi_uy/ui/map/bondi_map.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _frame = Duration(microseconds: 1000000 ~/ 60);

void main() {
  tearDown(() {
    CameraTrail.on = false;
    CameraTrail.reset();
  });

  testWidgets('walking after the bus, the camera moves without steps', (
    tester,
  ) async {
    final a = await Harness.mount(
      tester,
      prefix: 'camera_steady',
      demo: true,
      language: Language.en,
    );
    await a.wait(const Duration(seconds: 2));
    await a.tap('demo-destination-tres-cruces');
    await a.until(
      () =>
          a.phase is OptionsPhase &&
          (a.phase as OptionsPhase).status == OptionsStatus.ready,
      reason: 'options',
    );
    await a.wait(const Duration(milliseconds: 1500));
    await tester.tap(find.byKey(const ValueKey('start-trip')));
    // To the walk after the bus ride (the last step).
    var rode = false;
    while (true) {
      final f = a.phase as TripPhase;
      if (f.currentLeg is BusLeg) rode = true;
      if (rode && f.currentLeg is WalkLeg) break;
      expect(f.status, isNot(TripStatus.completed), reason: 'walk not found');
      await a.wait(const Duration(milliseconds: 50), step: _frame);
    }
    // The reframing for the walk plays first; then the camera follows.
    await a.wait(const Duration(milliseconds: 900), step: _frame);
    CameraTrail.reset();
    CameraTrail.on = true;
    await a.wait(const Duration(milliseconds: 1500), step: _frame);
    CameraTrail.on = false;

    // Pixels per 1/60 s, tick by tick, while following the user.
    final ticks = CameraTrail.ticks;
    final speeds = <double>[];
    for (var i = 1; i < ticks.length; i++) {
      final (t0, c0, z0, f0) = ticks[i - 1];
      final (t1, c1, z1, f1) = ticks[i];
      if (!f0 || !f1 || t1 - t0 < 0.005) continue;
      final px = (c1 - c0).distance * 256 * math.pow(2, z1);
      speeds.add(px / (t1 - t0) / 60);
    }
    expect(speeds.length, greaterThan(60), reason: 'following the walk');
    final sorted = [...speeds]..sort();
    final median = sorted[sorted.length ~/ 2];
    expect(median, greaterThan(0.2), reason: 'the camera follows the walk');
    var still = 0, longestStill = 0;
    for (final v in speeds) {
      still = v < median * 0.2 ? still + 1 : 0;
      longestStill = math.max(longestStill, still);
    }
    expect(
      longestStill,
      lessThan(3),
      reason: 'standing still between readings ($speeds)',
    );
    expect(
      sorted.last,
      lessThan(median * 2.5),
      reason: 'jumping at a reading ($speeds)',
    );
    await a.close();
  });
}
