// The on-device planner: the timetable pack and the RAPTOR search.

import 'dart:typed_data';

import 'package:bondi_uy/logic/transit/raptor.dart';
import 'package:bondi_uy/logic/transit/timetable.dart';
import 'package:flutter_test/flutter_test.dart';

int hm(int h, int m) => h * 3600 + m * 60;

/// Stops on a line going east, ~1.1 km apart: A B C D E.
///   L1: A→B→C every 20 min from 8:00 (4 min per hop)
///   L2: C→D→E at 8:30, 9:00 (5 min per hop)
Timetable network() {
  const ids = ['A', 'B', 'C', 'D', 'E'];
  Pattern pattern(int route, List<int> stops, List<int> starts, int hop) {
    final n = stops.length;
    final arr = Int32List(n * starts.length), dep = Int32List(n * starts.length);
    for (var t = 0; t < starts.length; t++) {
      for (var i = 0; i < n; i++) {
        arr[t * n + i] = starts[t] + i * hop;
        dep[t * n + i] = starts[t] + i * hop + (i == 0 || i == n - 1 ? 0 : 30);
      }
      arr[t * n] = dep[t * n]; // the first arrival is the departure
    }
    return Pattern(route, Int32List.fromList(stops), arr, dep);
  }

  return Timetable(
    stopIds: ids,
    stopNames: ids,
    lat: Float64List.fromList([-34.9, -34.9, -34.9, -34.9, -34.9]),
    lng: Float64List.fromList([for (var i = 0; i < 5; i++) -56.2 + i * 0.012]),
    routes: const ['L1', 'L2'],
    patterns: [
      pattern(0, [0, 1, 2], [hm(8, 0), hm(8, 20), hm(8, 40)], 240),
      pattern(1, [2, 3, 4], [hm(8, 30), hm(9, 0)], 300),
    ],
  );
}

void main() {
  test('a timetable survives encode and decode', () {
    final tt = network();
    final back = Timetable.decode(tt.encode());
    expect(back.stopIds, tt.stopIds);
    expect(back.routes, tt.routes);
    expect(back.lat[3], closeTo(tt.lat[3], 1e-6));
    expect(back.lng[3], closeTo(tt.lng[3], 1e-6));
    expect(back.patterns, hasLength(2));
    for (var k = 0; k < 2; k++) {
      expect(back.patterns[k].stops, tt.patterns[k].stops);
      expect(back.patterns[k].arr, tt.patterns[k].arr);
      expect(back.patterns[k].dep, tt.patterns[k].dep);
    }
  });

  test('trips that run the same way share one template', () {
    // Three identical trips cost little more than one.
    final one = network().encode().length;
    expect(one, lessThan(200));
  });

  test('one bus, no transfer', () {
    final r = Router(network());
    final j = r.route(
      fromLat: -34.9, fromLng: -56.2,
      toLat: -34.9, toLng: -56.2 + 0.012 * 2,
      depart: hm(7, 55),
    )!;
    expect(j.buses, 1);
    final bus = j.legs.whereType<BusLeg>().single;
    expect(bus.line, 'L1');
    expect(bus.start, hm(8, 0));
    expect(bus.end, hm(8, 8));
    expect(j.arrival, bus.end);
  });

  test('a transfer waits for the second bus, with slack', () {
    final r = Router(network());
    final j = r.route(
      fromLat: -34.9, fromLng: -56.2,
      toLat: -34.9, toLng: -56.2 + 0.012 * 4,
      depart: hm(7, 55),
    )!;
    // L1 reaches C at 8:08; L2 leaves C at 8:30 and reaches E at 8:40.
    expect(j.legs.whereType<BusLeg>().map((l) => l.line), ['L1', 'L2']);
    expect(j.transfers, 1);
    expect(j.arrival, hm(8, 40));
  });

  test('a bus is missed if it leaves before you can get there', () {
    final r = Router(network());
    final j = r.route(
      fromLat: -34.9, fromLng: -56.2,
      toLat: -34.9, toLng: -56.2 + 0.012 * 2,
      depart: hm(8, 1),
    )!;
    expect(j.legs.whereType<BusLeg>().single.start, hm(8, 20));
  });

  test('a short trip is walked; nothing reachable gives null', () {
    final r = Router(network());
    final walk = r.route(
      fromLat: -34.9, fromLng: -56.2,
      toLat: -34.9, toLng: -56.2 + 0.002,
      depart: hm(8, 0),
    )!;
    expect(walk.buses, 0);
    expect(walk.legs.single, isA<WalkLeg>());
    final none = r.route(
      fromLat: -34.5, fromLng: -56.2,
      toLat: -34.9, toLng: -56.2,
      depart: hm(8, 0),
    );
    expect(none, isNull);
  });
}
