// The trip planner on the phone: the timetable and street packs bundled in
// assets/planner, searched with RAPTOR (lib/logic/transit). It returns the
// same PlannedTrips as PlannerOtp (see interpretPlanOtp), so the rest of the
// app does not know which one ran.
//
// The packs are unpacked and the search built in a background isolate, the
// first time each kind of day is needed (today's, as soon as the planner is
// created).

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../contract/model.dart';
import '../ports.dart';
import '../transit/gunzip.dart';
import '../transit/raptor.dart' as tr;
import '../transit/streets.dart';
import '../transit/timetable.dart';
import 'plan_format.dart' show normalizedStopName, timeMontevideo;

/// Where the packs are in the bundle.
const plannerAssetDir = 'assets/planner';

/// The timetable of one kind of day.
enum DayType { weekday, saturday, sunday }

/// National holidays with a fixed date (month, day), which use the Sunday
/// timetable. Carnival, Semana de Turismo and the holidays that move with the
/// calendar are not covered.
const _fixedHolidays = {(1, 1), (5, 1), (7, 18), (8, 25), (12, 25)};

/// The timetable of a calendar day in Montevideo (only its date is read).
DayType dayTypeOf(DateTime day) {
  if (_fixedHolidays.contains((day.month, day.day))) return DayType.sunday;
  return switch (day.weekday) {
    DateTime.saturday => DayType.saturday,
    DateTime.sunday => DayType.sunday,
    _ => DayType.weekday,
  };
}

const _daySeconds = 24 * 3600;

/// Before this time (seconds past midnight) the trips of the day before still
/// run: a Sunday's last bus can leave at 00:50 on Monday.
const _lateNight = 3 * 3600;

class PlannerLocal implements TripPlanner {
  final AssetBundle _bundle;
  final NetworkCatalog? _catalog;
  final _routers = <DayType, Future<tr.Router>>{};

  /// [catalog] gives the GTFS shapes that the bus legs follow (straight lines
  /// without it). Starts loading today's timetable.
  PlannerLocal({AssetBundle? bundle, NetworkCatalog? catalog})
    : _bundle = bundle ?? rootBundle,
      _catalog = catalog {
    _router(dayTypeOf(timeMontevideo(DateTime.now()))).ignore();
  }

  Future<tr.Router> _router(DayType day) =>
      _routers[day] ??= _load(day).catchError((Object e) {
        _routers.remove(day); // the next query tries again
        throw ServiceError('local', e);
      });

  Future<tr.Router> _load(DayType day) async {
    final timetable = await _asset('$plannerAssetDir/${day.name}.bin.gz');
    final streets = await _asset('$plannerAssetDir/streets.bin.gz');
    return compute(_buildRouter, (timetable, streets));
  }

  Future<Uint8List> _asset(String key) async {
    final data = await _bundle.load(key);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) async {
    try {
      // The feed's clock is Montevideo's (UTC-3, no daylight saving time).
      final wall = timeMontevideo(exit);
      final today = DateTime.utc(wall.year, wall.month, wall.day);
      final depart = wall.hour * 3600 + wall.minute * 60 + wall.second;

      final options = <_Option>[];
      final router = await _router(dayTypeOf(today));
      options.addAll(_optionsOf(router, origin, destination, depart, 0));
      if (depart < _lateNight) {
        final yesterday = today.subtract(const Duration(days: 1));
        final before = await _router(dayTypeOf(yesterday));
        options.addAll(
          _optionsOf(
            before,
            origin,
            destination,
            depart + _daySeconds,
            -_daySeconds,
          ),
        );
      }

      final midnight =
          DateTime.utc(
            today.year,
            today.month,
            today.day,
            3,
          ).millisecondsSinceEpoch;
      final chosen = _undominated(options).take(8).toList();
      final trips = <PlannedTrip>[];
      for (final (i, o) in chosen.indexed) {
        trips.add(await _planned(o, i, midnight));
      }
      return trips;
    } on ServiceError {
      rethrow;
    } catch (e) {
      throw ServiceError('local', e);
    }
  }

  List<_Option> _optionsOf(
    tr.Router router,
    Coordinate from,
    Coordinate to,
    int depart,
    int offset,
  ) => [
    for (final j in router.routeOptions(
      fromLat: from.lat,
      fromLng: from.lng,
      toLat: to.lat,
      toLng: to.lng,
      depart: depart,
    ))
      _Option(j, offset, router),
  ];

  /// The trip as the app shows it: the legs of interpretPlanOtp (ids, walks
  /// under 15 m dropped, the next stop of each walk), with the GTFS shape of
  /// each bus. [midnight] is the instant of today's midnight.
  Future<PlannedTrip> _planned(_Option o, int index, int midnight) async {
    final tt = o.router.tt;
    final legs = o.journey.legs;
    final out = <Leg>[];
    final shapes = <String, String>{};
    final signature = StringBuffer();
    var walk = 0.0;
    // Like OTP, the walk to the first bus is shifted to arrive as it leaves:
    // the trip starts at [o.departure], with no wait at the first stop.
    final exitSec = o.departure;
    var previousEnd = exitSec;

    for (var i = 0; i < legs.length; i++) {
      final leg = legs[i];
      if (leg is tr.WalkLeg) {
        final path = leg.path!;
        walk += path.meters;
        final shift = i == 0 ? exitSec - (leg.start + o.offset) : 0;
        final start = leg.start + o.offset + shift,
            end = leg.end + o.offset + shift;
        previousEnd = end;
        final next = i + 1 < legs.length ? legs[i + 1] : null;
        final toward =
            next is tr.BusLeg
                ? _stopAt(tt, tt.patterns[next.pattern].stops[next.board])
                : null;
        // RAPTOR can walk to another stop and from there to the destination:
        // for the user (and in OTP) that is one walk.
        final before = out.isNotEmpty ? out.last : null;
        if (before is WalkLeg) {
          out[out.length - 1] = WalkLeg(
            id: before.id,
            geometry: [...before.geometry, ..._points(path).skip(1)],
            distanceMeters: before.distanceMeters + path.meters.round(),
            durationSeconds: before.durationSeconds + (end - start),
            towardStop: toward,
          );
          continue;
        }
        // A walk of a few meters (a transfer at the same stop) is no step.
        if (path.meters < 15 && out.isNotEmpty) continue;
        out.add(
          WalkLeg(
            id: 'c$i',
            geometry: _points(path),
            distanceMeters: path.meters.round(),
            durationSeconds: end - start,
            towardStop: toward,
          ),
        );
      } else if (leg is tr.BusLeg) {
        final start = leg.start + o.offset, end = leg.end + o.offset;
        final p = tt.patterns[leg.pattern];
        final boarding = _stopAt(tt, p.stops[leg.board]);
        final alighting = _stopAt(tt, p.stops[leg.alight]);
        final headsign = p.headsign.isEmpty ? null : p.headsign;
        out.add(
          WaitLeg(
            id: 'e$i',
            stop: boarding,
            line: leg.line,
            destinationLine: headsign,
            waitScheduledSeconds: math.max(0, start - previousEnd),
          ),
        );
        final between = [
          for (var k = leg.board + 1; k < leg.alight; k++)
            _stopAt(tt, p.stops[k]),
        ];
        final shape = p.shape.isEmpty ? null : await _shape(p.shape);
        final geometry = _busGeometry(
          shape,
          boarding.coordinate,
          alighting.coordinate,
        );
        out.add(
          BusLeg(
            id: 'b$i',
            line: leg.line,
            destinationLine: headsign,
            boarding: boarding,
            alighting: alighting,
            stopsIntermediate: between,
            geometry: geometry,
            distanceMeters: _length(geometry).round(),
            durationSeconds: end - start,
          ),
        );
        if (p.shape.isNotEmpty) shapes['b$i'] = p.shape;
        signature.write('${leg.line}@${boarding.id}>${alighting.id};');
        previousEnd = end;
      }
    }

    final buses = o.journey.buses;
    final hash =
        signature.isEmpty
            ? 'walk'
            : signature.toString().hashCode.toUnsigned(32).toRadixString(16);
    final option = TripOption(
      id: 'local-$index-$hash',
      durationSeconds: o.arrival - exitSec,
      exit: _instant(midnight, exitSec),
      arrival: _instant(midnight, o.arrival),
      walkMeters: walk.round(),
      transfers: buses > 0 ? buses - 1 : 0,
      recommended: false,
      legs: out,
    );
    return PlannedTrip(option, shapeByLeg: shapes);
  }

  Future<List<Coordinate>?> _shape(String id) async {
    final catalog = _catalog;
    if (catalog == null) return null;
    try {
      return await catalog.shape(id);
    } catch (_) {
      return null; // the bus is drawn as a straight line
    }
  }
}

/// Runs in a background isolate: the packs are unpacked and the search built.
tr.Router _buildRouter((Uint8List, Uint8List) packs) {
  final tt = Timetable.decode(gunzipBytes(packs.$1));
  final streets = StreetGraph.decode(gunzipBytes(packs.$2));
  return tr.Router(tt, const tr.RouterConfig(), streets);
}

/// A journey and the offset that makes its times count from today's midnight
/// (-86400 for the day before).
class _Option {
  final tr.Journey journey;
  final int offset;
  final tr.Router router;
  _Option(this.journey, this.offset, this.router);

  int get arrival => journey.arrival + offset;
  int get buses => journey.buses;

  /// The latest time to leave and still catch the first bus (the walk to the
  /// first stop included); without a bus, the time the walk starts.
  int get departure {
    final access = journey.legs.first;
    final bus = journey.legs.whereType<tr.BusLeg>().firstOrNull;
    if (bus == null) return access.start + offset;
    return bus.start - (access.end - access.start) + offset;
  }
}

/// The options that no other one beats: arriving no later, with no more buses
/// and leaving no earlier, and better in one of them. Sorted by arrival.
List<_Option> _undominated(List<_Option> all) {
  final seen = <(int, int, int)>{};
  final distinct = [
    for (final o in all)
      if (seen.add((o.arrival, o.buses, o.departure))) o,
  ];
  final kept = [
    for (final o in distinct)
      if (!distinct.any((p) => _beats(p, o))) o,
  ];
  kept.sort(
    (a, b) =>
        a.arrival != b.arrival
            ? a.arrival.compareTo(b.arrival)
            : a.buses.compareTo(b.buses),
  );
  return kept;
}

bool _beats(_Option a, _Option b) =>
    a.arrival <= b.arrival &&
    a.buses <= b.buses &&
    a.departure >= b.departure &&
    (a.arrival < b.arrival || a.buses < b.buses || a.departure > b.departure);

Stop _stopAt(Timetable tt, int i) => Stop(
  id: tt.stopIds[i],
  name: normalizedStopName(tt.stopNames[i]),
  coordinate: Coordinate(tt.lat[i], tt.lng[i]),
);

DateTime _instant(int midnight, int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(midnight + seconds * 1000);

List<Coordinate> _points(tr.WalkPath p) => [
  for (var i = 0; i < p.lat.length; i++) Coordinate(p.lat[i], p.lng[i]),
];

/// The GTFS shape between the boarding and the alighting stop, cut at the
/// nearest points of the shape. A straight line when there is no shape.
List<Coordinate> _busGeometry(
  List<Coordinate>? shape,
  Coordinate from,
  Coordinate to,
) {
  if (shape == null || shape.length < 2) return [from, to];
  final a = _nearest(shape, from, 0);
  final b = _nearest(shape, to, a);
  if (b <= a) return [from, to];
  return [from, ...shape.sublist(a, b + 1), to];
}

int _nearest(List<Coordinate> points, Coordinate p, int from) {
  var best = from;
  var bestD = double.infinity;
  for (var i = from; i < points.length; i++) {
    final d = tr.meters(p.lat, p.lng, points[i].lat, points[i].lng);
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

double _length(List<Coordinate> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += tr.meters(
      points[i - 1].lat,
      points[i - 1].lng,
      points[i].lat,
      points[i].lng,
    );
  }
  return total;
}
