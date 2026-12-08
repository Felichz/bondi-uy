// Seen on a phone (bondiuy.medanolabs.com): going from one trip option to
// the next, the bus slid across the map from where the first option's bus was
// to the second one's. Each option has its own bus: the map must show another
// bus there (the old one fades where it was), not move the same one.

import 'package:bondi_uy/contract/model.dart';
import 'package:bondi_uy/ui/map/movement.dart';
import 'package:bondi_uy/ui/map/projection.dart';
import 'package:bondi_uy/ui/map/scene.dart';
import 'package:bondi_uy/ui/map/vehicles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // One avenue running east; the two options' buses are 150 m apart on it
  // (closer than the 400 m jump that alone would say "another bus").
  const west = Coordinate(-34.9050, -56.1400);
  const east = Coordinate(-34.9050, -56.1300);
  const avenue = [west, east];
  Coordinate along(double meters) => fromMercator(
    mercator(west) +
        (mercator(east) - mercator(west)) *
            (meters /
                ((mercator(east) - mercator(west)).distance * metersByUnit)),
  );

  MapScene withBus(Coordinate at, String? vehicle) => MapScene(
    marks: [
      MarkerBus(at, line: '104', live: true, path: avenue, vehicle: vehicle),
    ],
  );

  double metersBetween(Coordinate a, Coordinate b) =>
      (mercator(a) - mercator(b)).distance * metersByUnit;

  test('another option\'s bus appears where it is, it does not slide', () {
    final v = VehiclesScene();
    final first = along(300), second = along(450);
    v.synchronize(withBus(first, 'option-1'), 0, fuse: true);
    v.advance(1);
    v.shown(withBus(first, 'option-1'), 1); // drawn, as every frame
    // The person swipes to the second option.
    v.synchronize(withBus(second, 'option-2'), 1, fuse: true);
    v.advance(1.1);
    final shown = v.shown(withBus(second, 'option-2'), 1.1);
    final bus = shown.marks.whereType<MarkerBus>().toList();
    // The new one is already where its reading says, and the old one is
    // still drawn where it was, fading out.
    expect(
      bus.any((m) => metersBetween(m.coordinate, second) < 1),
      isTrue,
      reason: 'the second option\'s bus is at its own position',
    );
    expect(
      bus.any((m) => metersBetween(m.coordinate, first) < 1),
      isTrue,
      reason: 'the first option\'s bus fades where it was',
    );
  });

  test('the same bus, with a new reading ahead, still glides', () {
    final v = VehiclesScene();
    v.synchronize(withBus(along(300), 'option-1'), 0, fuse: true);
    v.advance(4);
    v.shown(withBus(along(300), 'option-1'), 4);
    v.synchronize(withBus(along(340), 'option-1'), 4, fuse: true);
    v.advance(4.1);
    final shown = v.shown(withBus(along(340), 'option-1'), 4.1);
    final bus = shown.marks.whereType<MarkerBus>().single;
    // Between readings it moves continuously: not snapped to the new one.
    expect(metersBetween(bus.coordinate, along(340)), greaterThan(1));
  });
}
