// Alternatives (routeOptions), walk geometry and the pack's shape/headsign.

import 'dart:typed_data';

import 'package:bondi_uy/logic/transit/raptor.dart';
import 'package:bondi_uy/logic/transit/streets.dart';
import 'package:bondi_uy/logic/transit/timetable.dart';
import 'package:flutter_test/flutter_test.dart';

int hm(int h, int m) => h * 3600 + m * 60;

/// [starts] are the first departures; [hop] seconds between stops.
Pattern pattern(int route, List<int> stops, List<int> starts, int hop, {String shape = '', String headsign = ''}) {
  final n = stops.length;
  final arr = Int32List(n * starts.length), dep = Int32List(n * starts.length);
  for (var t = 0; t < starts.length; t++) {
    for (var i = 0; i < n; i++) {
      arr[t * n + i] = starts[t] + i * hop;
      dep[t * n + i] = starts[t] + i * hop + (i == 0 || i == n - 1 ? 0 : 30);
    }
    arr[t * n] = dep[t * n];
  }
  return Pattern(route, Int32List.fromList(stops), arr, dep, shape: shape, headsign: headsign);
}

/// Stops A B C D E on a line, ~3.6 km apart (too far to walk between them,
/// so the rounds are all there is to see).
///   L1: A→B→C at 8:00, 8:20, 8:40 (4 min per hop)
///   L2: C→D→E at 8:30, 9:00 (5 min per hop)
Timetable line() {
  const ids = ['A', 'B', 'C', 'D', 'E'];
  return Timetable(
    stopIds: ids,
    stopNames: ids,
    lat: Float64List.fromList([-34.9, -34.9, -34.9, -34.9, -34.9]),
    lng: Float64List.fromList([for (var i = 0; i < 5; i++) lngOf(i)]),
    routes: const ['L1', 'L2'],
    patterns: [
      pattern(0, [0, 1, 2], [hm(8, 0), hm(8, 20), hm(8, 40)], 240, shape: 'S1', headsign: 'C'),
      pattern(1, [2, 3, 4], [hm(8, 30), hm(9, 0)], 300, headsign: 'E'),
    ],
  );
}

/// Coordinates of stop [i] of [line].
double latOf(int i) => -34.9;
double lngOf(int i) => -56.2 + i * 0.04;

void main() {
  test('the pack keeps the shape and headsign of each pattern', () {
    final back = Timetable.decode(line().encode());
    expect(back.patterns[0].shape, 'S1');
    expect(back.patterns[0].headsign, 'C');
    expect(back.patterns[1].shape, '');
    expect(back.patterns[1].headsign, 'E');
  });

  test('a later round that arrives earlier is an option too', () {
    // A→D by a direct bus that arrives at 9:00; A→B→D by two buses that arrive
    // at 8:30. Both are options, the faster one first.
    const ids = ['A', 'B', 'D'];
    final tt = Timetable(
      stopIds: ids,
      stopNames: ids,
      lat: Float64List.fromList([-34.9, -34.9, -34.9]),
      lng: Float64List.fromList([-56.2, -56.16, -56.1]), // B 3.6 km, D 10 km away
      routes: const ['D1', 'X1', 'Y1'],
      patterns: [
        Pattern(0, Int32List.fromList([0, 2]), Int32List.fromList([hm(8, 0), hm(9, 0)]),
            Int32List.fromList([hm(8, 0), hm(9, 0)])),
        Pattern(1, Int32List.fromList([0, 1]), Int32List.fromList([hm(8, 0), hm(8, 5)]),
            Int32List.fromList([hm(8, 0), hm(8, 5)])),
        Pattern(2, Int32List.fromList([1, 2]), Int32List.fromList([hm(8, 10), hm(8, 30)]),
            Int32List.fromList([hm(8, 10), hm(8, 30)])),
      ],
    );
    final options = Router(tt).routeOptions(
      fromLat: -34.9, fromLng: -56.2, toLat: -34.9, toLng: -56.1, depart: hm(7, 55),
    );
    expect(options.map((o) => o.arrival), [hm(8, 30), hm(9, 0)]);
    expect(options.map((o) => o.buses), [2, 1]);
    expect(options.first.legs.whereType<BusLeg>().map((l) => l.line), ['X1', 'Y1']);
  });

  test('later departures are more options, each trip listed once', () {
    final options = Router(line()).routeOptions(
      fromLat: latOf(0), fromLng: lngOf(0), toLat: latOf(4), toLng: lngOf(4),
      depart: hm(7, 55), maxOptions: 20,
    );
    // Through L1 and L2: the 8:00 bus, then the 8:20 (A→C in time for the
    // 8:30 L2), then the 8:40 (C at 8:48, the 9:00 L2).
    final twoBuses = options.where((o) => o.buses == 2).toList();
    expect(twoBuses.map((o) => o.arrival), [hm(8, 40), hm(8, 40), hm(9, 10)]);
    expect(twoBuses.map((o) => o.legs.whereType<BusLeg>().first.start), [hm(8, 0), hm(8, 20), hm(8, 40)]);
    // Options that end with a walk after one bus are the same search's rounds.
    expect(options.where((o) => o.buses == 1).every((o) => o.legs.last is WalkLeg), isTrue);
    final keys = {for (final o in options) o.legs.whereType<BusLeg>().map((l) => '${l.line}${l.start}').join()};
    expect(keys, hasLength(options.length));
    expect(options.map((o) => o.arrival).toList(), [...options.map((o) => o.arrival)]..sort());
  });

  test('no more than maxOptions', () {
    final options = Router(line()).routeOptions(
      fromLat: latOf(0), fromLng: lngOf(0), toLat: latOf(4), toLng: lngOf(4),
      depart: hm(7, 55), maxOptions: 2,
    );
    expect(options, hasLength(2));
  });

  group('walk geometry', () {
    // The street of transit_test.dart: east from (-35, -56) for 1 km, then
    // north for 1 km. Stops S (on the north leg) and T (further north).
    StreetGraph ell() {
      const kx = 111320 * 0.8191;
      return StreetGraph(
        Float64List.fromList([-35.0, -35.0, -35.0 + 1000 / 111320]),
        Float64List.fromList([-56.0, -56.0 + 1000 / kx, -56.0 + 1000 / kx]),
        Int32List.fromList([0, 1]),
        Int32List.fromList([1, 2]),
        Float32List.fromList([1000, 1000]),
      );
    }

    test('a walk along the streets is its polyline and its meters', () {
      final g = ell();
      const kx = 111320 * 0.8191;
      final origin = g.snap(-35.0, -56.0 + 900 / kx)!;
      final target = g.snap(-35.0 + 100 / 111320, -56.0 + 1000 / kx)!;
      final w = g.walker()..run(origin, 5000);
      final path = w.pathTo(target)!;
      // 100 m to the corner, then 100 m north: 200 m along the streets.
      expect(path.meters, closeTo(200, 1));
      expect(path.lat, hasLength(3)); // origin point, corner, target point
      expect(path.lng[1], closeTo(-56.0 + 1000 / kx, 1e-6));
      // Beyond the limit (the walk is 154 s): no path.
      w.run(origin, 150);
      expect(w.pathTo(target), isNull);
    });

    test('the access walk of a journey has the streets as its geometry', () {
      final g = ell();
      const kx = 111320 * 0.8191;
      final tt = Timetable(
        stopIds: const ['S', 'T'],
        stopNames: const ['S', 'T'],
        lat: Float64List.fromList([-35.0 + 100 / 111320, -35.0 + 900 / 111320]),
        lng: Float64List.fromList([-56.0 + 1000 / kx, -56.0 + 1000 / kx]),
        routes: const ['N'],
        patterns: [
          Pattern(0, Int32List.fromList([0, 1]), Int32List.fromList([hm(8, 3), hm(8, 5)]),
              Int32List.fromList([hm(8, 3), hm(8, 5)])),
        ],
      );
      final options = Router(tt, const RouterConfig(link: 1), g).routeOptions(
        fromLat: -35.0, fromLng: -56.0 + 900 / kx,
        toLat: -35.0 + 900 / 111320, toLng: -56.0 + 1000 / kx,
        depart: hm(8, 0),
      );
      final access = options.first.legs.first as WalkLeg;
      expect(options.first.legs.first, isA<WalkLeg>());
      expect(access.toStop, 0);
      expect(access.path, isNotNull);
      expect(access.path!.meters, closeTo(200, 1.5));
      expect(access.path!.lat.first, closeTo(-35.0, 1e-9));
      expect(access.path!.lng.first, closeTo(-56.0 + 900 / kx, 1e-9));
      expect(access.path!.lat.last, closeTo(tt.lat[0], 1e-9));
      expect(access.path!.lng.last, closeTo(tt.lng[0], 1e-9));
    });

    test('a walk between stops without streets is a straight line times the detour', () {
      const ids = ['A', 'B', 'C', 'D'];
      final tt = Timetable(
        stopIds: ids,
        stopNames: ids,
        lat: Float64List.fromList([-34.9, -34.9, -34.9, -34.9]),
        lng: Float64List.fromList([-56.2, -56.188, -56.1873, -56.12]),
        routes: const ['L1', 'L2'],
        patterns: [
          Pattern(0, Int32List.fromList([0, 1, 2]), Int32List.fromList([hm(8, 0), hm(8, 4), hm(8, 7)]),
              Int32List.fromList([hm(8, 0), hm(8, 4), hm(8, 7)])),
          Pattern(1, Int32List.fromList([2, 3]), Int32List.fromList([hm(8, 8), hm(8, 20)]),
              Int32List.fromList([hm(8, 8), hm(8, 20)])),
        ],
      );
      final options = Router(tt).routeOptions(
        fromLat: -34.9, fromLng: -56.2, toLat: -34.9, toLng: -56.12, depart: hm(7, 55),
      );
      final walk = options.first.legs.whereType<WalkLeg>().singleWhere((w) => w.fromStop == 1);
      expect((walk.from, walk.to), ('B', 'C'));
      final straight = meters(-34.9, -56.188, -34.9, -56.1873);
      expect(walk.path!.lat, hasLength(2));
      expect(walk.path!.meters, closeTo(straight * 1.287, 0.01));
    });
  });
}
