// Among the options, the camera can come close to where you are and the
// first stop, to see on the map how much there is to walk.

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/logic/simulation/demo.dart';
import 'package:bondi_uy/ui/map/framing.dart';
import 'package:bondi_uy/ui/map/scene.dart';
import 'package:bondi_uy/ui/ui_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../logic/route_demo.dart';
import 'harness.dart';

void main() {
  test('"see the walk" frames you and the first stop, not the whole trip', () {
    final states = traverseDemo(
      destination: destinationsDemo.first,
      inOptions: const Duration(seconds: 5),
    );
    final s =
        states
            .where((e) => e.s.phase is OptionsPhase)
            .lastWhere((e) => (e.s.phase as OptionsPhase).options.isNotEmpty)
            .s;
    final f = s.phase as OptionsPhase;
    final o = f.options.firstWhere((o) => o.recommended);
    final trip = framingOf(s, const MapUiStatus())!;
    final walk = framingOf(s, const MapUiStatus(seeWalk: true))!;
    final stop = o.legs.whereType<WaitLeg>().first.stop.coordinate;
    expect(walk.key, isNot(trip.key), reason: 'changing mode reframes');
    expect(walk.points, contains(stop));
    expect(walk.points.first, f.origin ?? s.location.coordinate);
    expect(
      walk.points.length,
      lessThan(trip.points.length),
      reason: 'the bus ride and the destination are left out',
    );
  });

  testWidgets('the button switches between the walk and the whole trip', (
    tester,
  ) async {
    final a = await Harness.mount(tester, prefix: 'camera_walk', demo: true);
    await a.wait(const Duration(seconds: 1));
    await a.searchSquare();
    await a.wait(const Duration(seconds: 2));
    expect(find.text('Ver la caminata'), findsOneWidget);
    await a.tap('button-see-walk');
    await a.wait(const Duration(seconds: 1));
    expect(a.container.read(seeWalkProvider), isTrue);
    expect(find.text('Ver todo el viaje'), findsOneWidget);
    await a.capture('walk');
    await a.tap('button-see-walk');
    await a.wait(const Duration(milliseconds: 500));
    expect(a.container.read(seeWalkProvider), isFalse);
    await a.close();
  });
}
