// The on-device planner: the timetable pack and the RAPTOR search.

import 'dart:typed_data';

import 'package:bondi_uy/logic/transit/raptor.dart';
import 'package:bondi_uy/logic/transit/streets.dart';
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

  test('a walk between stops beats a slower bus to the same stop', () {
    // L1 goes A → B → X → C; B and C are 60 m apart. Getting off at B and
    // walking reaches C at 8:05, in time for L2 at 8:08; staying on L1
    // reaches C at 8:10. The planner once kept the bus arrival at C and
    // missed L2 (a stop reached by bus could not be improved by a walk in
    // the same round).
    const ids = ['A', 'B', 'X', 'C', 'D'];
    final tt = Timetable(
      stopIds: ids,
      stopNames: ids,
      lat: Float64List.fromList([-34.9, -34.9, -34.89, -34.9, -34.9]),
      lng: Float64List.fromList([-56.2, -56.188, -56.188, -56.1873, -56.12]),
      routes: const ['L1', 'L2'],
      patterns: [
        Pattern(0, Int32List.fromList([0, 1, 2, 3]),
            Int32List.fromList([hm(8, 0), hm(8, 4), hm(8, 7), hm(8, 10)]),
            Int32List.fromList([hm(8, 0), hm(8, 4), hm(8, 7), hm(8, 10)])),
        Pattern(1, Int32List.fromList([3, 4]),
            Int32List.fromList([hm(8, 8), hm(8, 20), hm(8, 40), hm(8, 52)]),
            Int32List.fromList([hm(8, 8), hm(8, 20), hm(8, 40), hm(8, 52)])),
      ],
    );
    final j = Router(tt).route(
      fromLat: -34.9, fromLng: -56.2,
      toLat: -34.9, toLng: -56.12,
      depart: hm(7, 55),
    )!;
    expect(j.legs.whereType<BusLeg>().map((l) => '${l.line} ${l.from}>${l.to}'), ['L1 A>B', 'L2 C>D']);
    expect(j.legs.whereType<BusLeg>().last.start, hm(8, 8));
    final walk = j.legs[2] as WalkLeg;
    expect((walk.from, walk.to), ('B', 'C'));
    expect(walk.start, hm(8, 4));
  });

  group('streets', () {
    // A street going east from (0) to (1), 1 km, then north to (2), 1 km.
    // Nodes as an L; a stop at each end.
    StreetGraph ell() {
      const kx = 111320 * 0.8191; // meters per degree of longitude at -35
      return StreetGraph(
        Float64List.fromList([-35.0, -35.0, -35.0 + 1000 / 111320]),
        Float64List.fromList([-56.0, -56.0 + 1000 / kx, -56.0 + 1000 / kx]),
        Int32List.fromList([0, 1]),
        Int32List.fromList([1, 2]),
        Float32List.fromList([1000, 1000]),
      );
    }

    test('a point snaps to the nearest street, at its place along it', () {
      final g = ell();
      final s = g.snap(-35.0 + 20 / 111320, -56.0 + 300 / (111320 * 0.8191))!;
      expect(s.edge, 0);
      expect(s.pos, closeTo(300, 2));
      expect(s.offset, closeTo(20, 1));
      expect(g.snap(-34.9, -56.0), isNull); // 11 km away
    });

    // OTP 2.7: turning 90° walking costs 90 / 20 / 1.33 s.
    const corner = 90 / 20 / 1.33;

    test('walking follows the streets and pays for turning, as OTP does', () {
      final g = ell();
      final w = g.walker();
      final a = g.snap(-35.0, -56.0 + 900 / (111320 * 0.8191))!; // 100 m before the corner
      final b = g.snap(-35.0 + 100 / 111320, -56.0 + 1000 / (111320 * 0.8191))!; // 100 m after
      w.run(a, 5000);
      // Around the corner, 200 m (straight: 141 m), plus the turn.
      expect(w.to(b), closeTo(200 / 1.33 + corner, 0.5));
      w.run(a, 150);
      expect(w.to(b), double.infinity); // beyond the limit
    });

    test('a pedestrian traffic light adds 15 s; a dead end or a bend adds nothing', () {
      final base = ell();
      final g = StreetGraph(base.lat, base.lng, base.eu, base.ev, base.elen,
          nodeFlags: Uint8List.fromList([StreetGraph.real, StreetGraph.real | StreetGraph.signals, StreetGraph.real]));
      final a = g.snap(-35.0, -56.0 + 900 / (111320 * 0.8191))!;
      final b = g.snap(-35.0 + 100 / 111320, -56.0 + 1000 / (111320 * 0.8191))!;
      final w = g.walker()..run(a, 5000);
      expect(w.to(b), closeTo(200 / 1.33 + corner + 15, 0.5));
      // The corner as a mere bend of one street (not an intersection).
      final bend = StreetGraph(base.lat, base.lng, base.eu, base.ev, base.elen,
          nodeFlags: Uint8List.fromList([StreetGraph.real, 0, StreetGraph.real]));
      final w2 = bend.walker()..run(bend.snap(-35.0, -56.0 + 900 / (111320 * 0.8191))!, 5000);
      expect(w2.to(bend.snap(-35.0 + 100 / 111320, -56.0 + 1000 / (111320 * 0.8191))!), closeTo(200 / 1.33, 0.5));
    });

    test('the street graph survives encode and decode (to a meter)', () {
      final g = ell();
      final back = StreetGraph.decode(g.encode());
      expect(back.nodeCount, 3);
      expect(back.edgeCount, 2);
      expect(back.lat[2], closeTo(g.lat[2], 1e-5));
      expect(back.lng[1], closeTo(g.lng[1], 1e-5));
      expect(back.elen[0], 1000);
      final flags = StreetGraph(g.lat, g.lng, g.eu, g.ev, g.elen,
          nodeFlags: Uint8List.fromList([StreetGraph.real, 0, StreetGraph.real | StreetGraph.signals]),
          edgeFlags: Uint8List.fromList([StreetGraph.steps, 0]));
      final back2 = StreetGraph.decode(flags.encode());
      expect(back2.nodeFlags, flags.nodeFlags);
      expect(back2.edgeFlags, flags.edgeFlags);
    });

    test('the planner walks the streets to reach a stop', () {
      // The stop is 141 m away in a straight line but 200 m by the streets
      // (around the corner): 200 m at 1.33 m/s, plus the turn.
      final g = ell();
      const kx = 111320 * 0.8191;
      final tt = Timetable(
        stopIds: const ['S', 'T'],
        stopNames: const ['S', 'T'],
        lat: Float64List.fromList([-35.0 + 100 / 111320, -35.0 + 900 / 111320]),
        lng: Float64List.fromList([-56.0 + 1000 / kx, -56.0 + 1000 / kx]),
        routes: const ['N'],
        patterns: [
          Pattern(0, Int32List.fromList([0, 1]),
              Int32List.fromList([hm(8, 3), hm(8, 5)]),
              Int32List.fromList([hm(8, 3), hm(8, 5)])),
        ],
      );
      final r = Router(tt, const RouterConfig(link: 1), g);
      final j = r.route(
        fromLat: -35.0, fromLng: -56.0 + 900 / kx,
        toLat: -35.0 + 900 / 111320, toLng: -56.0 + 1000 / kx,
        depart: hm(8, 0),
      )!;
      final access = j.legs.first as WalkLeg;
      expect(access.to, 'S');
      expect(access.end - access.start, closeTo(200 / 1.33 + corner, 1));
      expect(j.legs.whereType<BusLeg>().single.line, 'N');
    });
  });

  test('walks between stops: only the nearest stop of each line, as OTP builds them', () {
    // From A, two stops of the same line L1 are near: B (110 m) and C (220 m).
    // Only B gets a walk; C would only add a later place to catch the same
    // bus. D is on another line, so it gets one too. The last stop of a line
    // doesn't count (nobody boards there).
    const ids = ['A', 'B', 'C', 'D', 'Z'];
    final tt = Timetable(
      stopIds: ids,
      stopNames: ids,
      lat: Float64List.fromList([-34.9, -34.9, -34.9, -34.899, -34.95]),
      lng: Float64List.fromList([-56.2, -56.1988, -56.1976, -56.2, -56.3]),
      routes: const ['L1', 'L2'],
      patterns: [
        Pattern(0, Int32List.fromList([1, 2, 4]),
            Int32List.fromList([hm(8, 0), hm(8, 1), hm(8, 9)]),
            Int32List.fromList([hm(8, 0), hm(8, 1), hm(8, 9)])),
        Pattern(1, Int32List.fromList([3, 4]),
            Int32List.fromList([hm(8, 0), hm(8, 9)]),
            Int32List.fromList([hm(8, 0), hm(8, 9)])),
      ],
    );
    final r = Router(tt);
    final from = {for (final (t, _) in r.footpathsFrom(0)) ids[t]};
    expect(from, {'B', 'D'});
  });
}

