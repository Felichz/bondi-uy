// The on-device planner: which timetable a day uses, the trips after
// midnight, and the same shape of trip that OTP gives (interpretPlanOtp).

import 'dart:io' show GZipCodec;
import 'dart:typed_data';

import 'package:bondi_uy/contract/model.dart';
import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/local_planner.dart';
import 'package:bondi_uy/logic/transit/streets.dart';
import 'package:bondi_uy/logic/transit/timetable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

int hm(int h, int m) => h * 3600 + m * 60;

Uint8List _gz(Uint8List b) => Uint8List.fromList(GZipCodec().encode(b));

/// Assets in memory, by key.
class MemoryBundle extends CachingAssetBundle {
  final Map<String, Uint8List> files;
  MemoryBundle(this.files);

  @override
  Future<ByteData> load(String key) async {
    final b = files[key];
    if (b == null) throw ArgumentError('no asset $key');
    return ByteData.sublistView(b);
  }
}

/// A street far from every stop: all walks are straight lines.
Uint8List _streetsFarAway() {
  final g = StreetGraph(
    Float64List.fromList([-33.0, -33.0]),
    Float64List.fromList([-55.0, -55.001]),
    Int32List.fromList([0]),
    Int32List.fromList([1]),
    Float32List.fromList([100]),
  );
  return _gz(g.encode());
}

/// Two stops A and B, 1.1 km apart, on one line; [late] adds a route N1 from A
/// to B that leaves at 24:30 (the night service of the day before).
Timetable _timetable({
  required List<int> starts,
  int? late,
  String shape = '',
}) {
  const ids = ['A', 'B'];
  final patterns = <Pattern>[
    Pattern(
      0,
      Int32List.fromList([0, 1]),
      Int32List.fromList([
        for (final s in starts) ...[s, s + 240],
      ]),
      Int32List.fromList([
        for (final s in starts) ...[s, s + 240],
      ]),
      headsign: 'PLAZA',
    ),
  ];
  if (late != null) {
    patterns.add(
      Pattern(
        1,
        Int32List.fromList([0, 1]),
        Int32List.fromList([late, late + 240]),
        Int32List.fromList([late, late + 240]),
        shape: shape,
        headsign: 'CENTRO',
      ),
    );
  }
  return Timetable(
    stopIds: ids,
    stopNames: const ['Parada A', 'Parada B'],
    lat: Float64List.fromList([-34.9, -34.9]),
    lng: Float64List.fromList([-56.2, -56.19]),
    routes: late == null ? const ['L1'] : const ['L1', 'N1'],
    patterns: patterns,
  );
}

Uint8List _pack(Timetable tt) => _gz(tt.encode());

/// Pack for each day: weekdays run L1 at 8:00 and 8:20; Sundays also run N1
/// from A at 24:30 (00:30 on Monday).
MemoryBundle _bundle({String shape = 'S1'}) {
  final weekday = _pack(_timetable(starts: [hm(8, 0), hm(8, 20)]));
  final sunday = _pack(
    _timetable(starts: [hm(8, 0)], late: hm(24, 30), shape: shape),
  );
  return MemoryBundle({
    'assets/planner/weekday.bin.gz': weekday,
    'assets/planner/saturday.bin.gz': weekday,
    'assets/planner/sunday.bin.gz': sunday,
    'assets/planner/streets.bin.gz': _streetsFarAway(),
  });
}

/// The GTFS shape of the route N1 (three points from A to B).
class _Shapes implements NetworkCatalog {
  @override
  Future<List<NetworkStop>> stops() async => const [];

  @override
  Future<List<Coordinate>?> shape(String shapeId) async =>
      shapeId == 'S1'
          ? const [
            Coordinate(-34.9, -56.2),
            Coordinate(-34.9, -56.195),
            Coordinate(-34.9, -56.19),
          ]
          : null;
}

/// The structural checks the app relies on for OTP trips (see the fixture
/// tests in trip_navigator_test.dart): walk, wait, bus, walk; each bus is
/// preceded by its wait at the same stop; walks lead to the next stop; the
/// bus has its shape and geometry.
void expectOtpShape(PlannedTrip trip) {
  final o = trip.option;
  final bus = o.legs.whereType<BusLeg>().single;
  expect(o.legs.map((t) => t.runtimeType.toString()), [
    'WalkLeg',
    'WaitLeg',
    'BusLeg',
    'WalkLeg',
  ]);
  expect(o.lines, [bus.line]);
  expect(bus.boarding.id, 'A');
  expect(bus.alighting.id, 'B');
  expect(bus.geometry.length, greaterThanOrEqualTo(2));
  expect(bus.geometry.first, bus.boarding.coordinate);
  expect(bus.geometry.last, bus.alighting.coordinate);
  expect((o.legs.first as WalkLeg).towardStop?.id, 'A');
  expect((o.legs.last as WalkLeg).isAtDestination, isTrue);
  expect(trip.shapeByLeg[bus.id], 'S1');
  expect(o.transfers, 0);
  expect(o.durationSeconds, o.arrival.difference(o.exit).inSeconds);
  for (final l in o.legs.whereType<WalkLeg>()) {
    expect(l.geometry.length, greaterThanOrEqualTo(2));
    expect(l.distanceMeters, greaterThanOrEqualTo(0));
  }
}

void main() {
  group('day of the timetable', () {
    test('Monday to Friday weekday, Saturday, Sunday', () {
      expect(dayTypeOf(DateTime.utc(2026, 12, 7)), DayType.weekday); // Monday
      expect(dayTypeOf(DateTime.utc(2026, 12, 11)), DayType.weekday); // Friday
      expect(dayTypeOf(DateTime.utc(2026, 12, 12)), DayType.saturday);
      expect(dayTypeOf(DateTime.utc(2026, 12, 13)), DayType.sunday);
    });

    test('the fixed national holidays run Sunday service', () {
      // Thursday 1 January, Friday 1 May, Saturday 18 July, Tuesday 25 August
      // (a weekday), Friday 25 December.
      expect(dayTypeOf(DateTime.utc(2027, 1, 1)), DayType.sunday);
      expect(dayTypeOf(DateTime.utc(2027, 5, 1)), DayType.sunday);
      expect(dayTypeOf(DateTime.utc(2027, 7, 18)), DayType.sunday);
      expect(dayTypeOf(DateTime.utc(2027, 8, 25)), DayType.sunday);
      expect(dayTypeOf(DateTime.utc(2027, 12, 25)), DayType.sunday);
      expect(dayTypeOf(DateTime.utc(2027, 12, 24)), DayType.weekday);
    });
  });

  group('PlannerLocal', () {
    test('a trip on the phone has the shape OTP gives', () async {
      final planner = PlannerLocal(bundle: _bundle(), catalog: _Shapes());
      // Monday 00:20 in Montevideo (03:20 UTC): the bus of the day before's
      // night service leaves at 00:30. The egress walk ends at the destination.
      final trips = await planner.plan(
        origin: const Coordinate(-34.9, -56.2),
        destination: const Coordinate(-34.9, -56.1873),
        exit: DateTime.utc(2026, 12, 7, 3, 20),
      );
      // The walk (no bus) arrives 40 s after the night bus, and the 8:00 bus
      // is not an option: walking reaches the next stop before it.
      expect(trips.map((t) => t.option.lines), [
        ['N1'],
        <String>[],
      ]);
      final night = trips.first;
      expectOtpShape(night);
      final o = night.option;
      // Like OTP, the trip starts when you have to leave to catch the bus
      // (the origin is at stop A: 00:30), not at the time asked, and there
      // is no wait at the first stop.
      expect(o.exit.isAtSameMomentAs(DateTime.utc(2026, 12, 7, 3, 30)), isTrue);
      expect(o.arrival.isAfter(DateTime.utc(2026, 12, 7, 3, 34)), isTrue);
      final wait = o.legs.whereType<WaitLeg>().single;
      expect(wait.waitScheduledSeconds, 0);
      expect(o.legs.whereType<BusLeg>().single.durationSeconds, 240);
      expect(o.legs.whereType<BusLeg>().single.destinationLine, 'CENTRO');
    });

    test('after the last bus only the walk is left', () async {
      final planner = PlannerLocal(bundle: _bundle(), catalog: _Shapes());
      // Monday 12:00: the last weekday bus left at 8:20, so only the walk
      // (1.1 km) is left.
      final trips = await planner.plan(
        origin: const Coordinate(-34.9, -56.2),
        destination: const Coordinate(-34.9, -56.19),
        exit: DateTime.utc(2026, 12, 7, 15, 0),
      );
      expect(trips, hasLength(1));
      expect(trips.single.option.legs.single, isA<WalkLeg>());
      expect(trips.single.option.lines, isEmpty);
    });

    test('a bus without shape is drawn as a straight line', () async {
      final planner = PlannerLocal(bundle: _bundle(shape: ''));
      final trips = await planner.plan(
        origin: const Coordinate(-34.9, -56.2),
        destination: const Coordinate(-34.9, -56.1873),
        exit: DateTime.utc(2026, 12, 7, 3, 20),
      );
      final night = trips.firstWhere((t) => t.option.lines.contains('N1'));
      final bus = night.option.legs.whereType<BusLeg>().single;
      expect(bus.geometry, [bus.boarding.coordinate, bus.alighting.coordinate]);
      expect(night.shapeByLeg, isEmpty);
    });

    test(
      'a walk to another stop and then to the destination is one walk',
      () async {
        // On one street (straight walks): A, then B 10 km east (the bus from A),
        // C 500 m past B (served by another line), the destination 2.6 km past
        // C. B is 50 min from the destination, beyond the 45 of the last walk,
        // so RAPTOR walks B → C and C → destination: two walks, one for the user.
        const m = 1 / 91290; // degrees of longitude per meter at this latitude
        const a = -56.30, b = a + 10000 * m, c = b + 500 * m, d = c + 2600 * m;
        final tt = Timetable(
          stopIds: const ['A', 'B', 'C'],
          stopNames: const ['Parada A', 'Parada B', 'Parada C'],
          lat: Float64List.fromList([-34.9, -34.9, -34.9]),
          lng: Float64List.fromList([a, b, c]),
          routes: const ['L1', 'L2'],
          patterns: [
            Pattern(
              0,
              Int32List.fromList([0, 1]),
              Int32List.fromList([hm(8, 0), hm(8, 10)]),
              Int32List.fromList([hm(8, 0), hm(8, 10)]),
            ),
            Pattern(
              1,
              Int32List.fromList([2, 0]),
              Int32List.fromList([hm(23, 0), hm(23, 30)]),
              Int32List.fromList([hm(23, 0), hm(23, 30)]),
            ),
          ],
        );
        final pack = _pack(tt);
        final planner = PlannerLocal(
          bundle: MemoryBundle({
            'assets/planner/weekday.bin.gz': pack,
            'assets/planner/saturday.bin.gz': pack,
            'assets/planner/sunday.bin.gz': pack,
            'assets/planner/streets.bin.gz': _streetsFarAway(),
          }),
        );
        final trips = await planner.plan(
          origin: const Coordinate(-34.9, a),
          destination: const Coordinate(-34.9, d),
          exit: DateTime.utc(2026, 12, 7, 11, 0), // Monday 8:00
        );
        final o = trips.firstWhere((t) => t.option.lines.contains('L1')).option;
        expect(o.legs.map((t) => t.runtimeType.toString()), [
          'WalkLeg',
          'WaitLeg',
          'BusLeg',
          'WalkLeg',
        ]);
        final last = o.legs.last as WalkLeg;
        expect(last.isAtDestination, isTrue);
        expect(
          last.geometry.first.lng,
          closeTo(b, 1e-5),
        ); // stop B (microdegrees in the pack)
        expect(last.geometry.last.lng, closeTo(d, 1e-9));
        expect(
          last.durationSeconds,
          o.arrival.difference(DateTime.utc(2026, 12, 7, 11, 10)).inSeconds,
        );
      },
    );

    test('missing packs are a service error', () async {
      final planner = PlannerLocal(bundle: MemoryBundle({}));
      await expectLater(
        planner.plan(
          origin: const Coordinate(-34.9, -56.2),
          destination: const Coordinate(-34.9, -56.19),
          exit: DateTime.utc(2026, 12, 7, 15, 0),
        ),
        throwsA(isA<ServiceError>()),
      );
    });
  });
}
