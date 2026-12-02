// The trip camera can follow the incoming bus instead of the user: some people
// care more about where the bus is coming from than where they are.

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/logic/simulation/demo.dart';
import 'package:bondi_uy/ui/map/framing.dart';
import 'package:bondi_uy/ui/map/scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../logic/route_demo.dart';
import 'harness.dart';

void main() {
  test('with "see the bus", the camera follows the bus while it comes', () {
    final states = traverseDemo(
      destination: destinationsDemo.first,
      inOptions: Duration.zero,
    );
    var withBus = 0, onBoard = 0;
    for (final e in states) {
      final f = e.s.phase;
      if (f is! TripPhase || f.status != TripStatus.inProgress) continue;
      final me = framingOf(e.s, const MapUiStatus())!;
      final bus = framingOf(e.s, const MapUiStatus(showBus: true))!;
      expect(
        me.anchor,
        Vehicles.user,
        reason: 'by default, it follows the user',
      );
      if (canSeeBus(f)) {
        withBus++;
        expect(bus.anchor, Vehicles.bus, reason: 'the bus is never left out');
        expect(bus.vehicles, contains(Vehicles.bus));
        expect(bus.vehicles, isNot(contains(Vehicles.user)));
        expect(bus.key, isNot(me.key), reason: 'changing mode reframes');
        expect(bus.tracking, Tracking.continuous);
      } else {
        // On the bus (the bus is the user) or no bus in view: there is no
        // other mode, even if one was chosen.
        if (f.currentLeg is BusLeg) onBoard++;
        expect(bus.anchor, me.anchor);
        expect(bus.key, me.key);
      }
    }
    expect(withBus, greaterThan(10), reason: 'there was an incoming bus');
    expect(onBoard, greaterThan(10), reason: 'and a ride on board the bus');
  });

  testWidgets(
    'the button appears with the bus coming, toggles and goes away on boarding',
    (tester) async {
      final a = await Harness.mount(
        tester,
        prefix: 'camera_bus',
        demo: true,
        velocity: 15,
      );
      await a.wait(const Duration(seconds: 2));
      final button = find.byKey(const ValueKey('button-camera'));
      await a.tap('demo-destination-plaza-independencia');
      await a.until(
        () =>
            a.phase is OptionsPhase &&
            (a.phase as OptionsPhase).status == OptionsStatus.ready,
      );
      await a.tap('start-trip');
      await a.until(
        () => a.phase is TripPhase && canSeeBus(a.phase as TripPhase),
        reason: 'an incoming bus',
      );
      await a.wait(const Duration(milliseconds: 400));
      expect(find.text('Ver el bus'), findsOneWidget);
      await a.capture('following_me');

      // With the bus already in sight there is nothing to go see: zoomed
      // out by hand until the whole route fits, the button goes away.
      double scale() =>
          tester
              .widget<AnimatedScale>(
                find.byKey(const ValueKey('button-camera-scale')),
              )
              .scale;
      expect(scale(), 1);
      final center =
          tester.getCenter(find.byType(Scaffold).first) - const Offset(0, 150);
      for (var i = 0; i < 3; i++) {
        final f1 = await tester.startGesture(center - const Offset(120, 0));
        final f2 = await tester.startGesture(center + const Offset(120, 0));
        for (var k = 1; k <= 10; k++) {
          await f1.moveTo(center - Offset(120 - 11.0 * k, 0));
          await f2.moveTo(center + Offset(120 - 11.0 * k, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await f1.up();
        await f2.up();
        await a.wait(const Duration(milliseconds: 300));
      }
      // The bus ends up under the step card: the map is pulled down.
      await tester.dragFrom(center, const Offset(0, 220));
      await a.wait(const Duration(milliseconds: 400));
      expect(scale(), 0, reason: 'the bus is in sight');
      await a.capture('bus_in_sight');
      // Back to following the user (re-center), the bus out of sight again.
      await a.tap('button-recenter');
      await a.wait(const Duration(seconds: 2));
      expect(scale(), 1, reason: 'the bus is out of sight again');

      await tester.tap(button);
      await a.wait(const Duration(seconds: 1));
      expect(find.text('Verme a mí'), findsOneWidget);
      await a.capture('following_the_bus');

      // On the bus the button goes away: you are the bus.
      await a.untilStep(2);
      await a.wait(const Duration(seconds: 1));
      expect(
        tester
            .widget<AnimatedScale>(
              find.byKey(const ValueKey('button-camera-scale')),
            )
            .scale,
        0,
      );
      await a.close();
    },
  );
}
