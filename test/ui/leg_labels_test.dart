// On the options screen every bus of the focused option has its line on its
// stretch of the map. Real OTP plan (local OTP, Monday 8:18): Colón ->
// Hospital de Clínicas, 148 + 546. The 546's label used to be tried only at
// the route's middle vertex, which fell on its stops and the destination, and
// was dropped: the map showed the 148 and not the 546. Found in the emulator
// videos (integration_test/trips_video_test.dart, trip 3).

import 'dart:convert';
import 'dart:io';

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/plan_format.dart';
import 'package:bondi_uy/ui/map/scene_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _colon = Coordinate(-34.8040, -56.2240);

class _ColonClinicas implements TripPlanner {
  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) async => interpretPlanOtp(
    jsonDecode(File('test/fixtures/otp_plan_colon.json').readAsStringSync())
        as Map<String, dynamic>,
  );
}

void main() {
  // Not on a shorter screen (393x725): there the 546's stretch is shorter
  // than its two stops, and a label over a stop would hide which one it is.
  for (final size in const [Size(412, 892), Size(360, 800)]) {
    final name = '${size.width.round()}x${size.height.round()}';
    testWidgets('each bus shows its line on the map ($name)', (tester) async {
      final a = await Harness.mount(
        tester,
        prefix: 'leg_labels_$name',
        size: size,
        origin: _colon,
        wrapPlan: (_) => _ColonClinicas(),
      );
      await a.wait(const Duration(seconds: 1));
      // The destination does not matter: the plan is the recorded one.
      await a.searchSquare();
      await a.wait(const Duration(seconds: 1));
      // The 329 is recommended (direct, little walking); the 148 + 546 is
      // the one that arrives first.
      await a.tap('choice-arrivesFirst');
      await a.wait(const Duration(seconds: 3));
      final focused = (a.phase as OptionsPhase).options.firstWhere(
        (o) => o.edges.contains(OptionEdge.arrivesFirst),
      );
      expect(focused.lines, ['148', '546']);
      await a.capture('options');
      final placed = SceneDrawer.last!.balloonsPlaced;
      for (final line in focused.lines) {
        expect(placed, contains(line), reason: 'drawn: $placed');
      }
      await a.close();
    });
  }
}
