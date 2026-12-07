// The race track while walking to the stop (the demo's trip to Tres Cruces,
// where the bus is further away than you): as you walk, your dot only moves
// toward the stop, and the bus only toward it as its minutes go down.
// A bug: the track was scaled to the longer of the two times, recomputed on
// each reading, so when the bus's minute went down your dot jumped back.

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/trip/trip_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('walking to the stop, your dot never goes back', (tester) async {
    final a = await Harness.mount(tester, prefix: 'race_track', demo: true);
    await a.wait(const Duration(seconds: 2));
    await a.tap('demo-destination-tres-cruces');
    await a.until(
      () =>
          a.phase is OptionsPhase &&
          (a.phase as OptionsPhase).status == OptionsStatus.ready,
      reason: 'options',
    );
    await a.tap('start-trip');
    raceShown = null;
    double? you, bus;
    int? meters;
    int? minutes;
    var readings = 0, busMoved = 0;
    while ((a.phase as TripPhase).currentStep == 0) {
      await a.wait(const Duration(milliseconds: 250));
      final f = a.phase as TripPhase;
      final shown = raceShown;
      final left = f.progress.metersLeft;
      final eta = f.busExpected?.minutes;
      if (f.currentStep != 0 || shown == null || left == null || eta == null) {
        continue;
      }
      if (you != null && left <= meters!) {
        expect(
          shown.you,
          lessThanOrEqualTo(you + 1e-9),
          reason: 'at $left m (was $meters m), bus in $eta min',
        );
      }
      if (bus != null && eta < minutes!) {
        expect(shown.bus, lessThan(bus), reason: 'bus $minutes → $eta min');
        busMoved++;
      }
      you = shown.you;
      bus = shown.bus;
      meters = left;
      minutes = eta;
      readings++;
    }
    expect(readings, greaterThan(5), reason: 'the race was on screen');
    expect(busMoved, greaterThan(0), reason: 'the bus came closer');
    await a.close();
  });
}
