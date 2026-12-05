// Trip planner over a [Timetable] (RAPTOR, Delling et al.): round k finds
// everywhere you can get using k buses, scanning each pattern once. No server.
// Walking goes over the [StreetGraph] when there is one, and otherwise is
// the straight line times a detour factor.
//
// [Router.route] gives the earliest arrival. [Router.routeOptions] gives
// several: one per round that arrives earlier than every option with fewer
// buses, and the same search again for later departures.

import 'dart:math' as math;
import 'dart:typed_data';

import 'streets.dart';
import 'timetable.dart';

class RouterConfig {
  /// Meters per second.
  final double walkSpeed;

  /// Street distance over straight-line distance, when walking without the
  /// street graph (1.287 is the median of OTP's walks in Montevideo).
  final double detour;

  /// Longest walk, in seconds, from the origin to a first stop and from a
  /// last stop to the destination (OTP: 45 min), and how many of the nearest
  /// stops are considered (OTP: 500).
  final double maxAccess;
  final int maxAccessStops;

  /// Longest walk between two stops, in seconds (OTP builds them up to its
  /// graph's maxTransferDuration, 10 min in backend/otp/build-config.json).
  final double maxTransfer;

  /// Longest walk with no bus at all, in seconds (OTP's
  /// maxDirectStreetDuration, 4 h).
  final double maxDirectWalk;

  /// How much of the straight link between a point (the user, a stop) and its
  /// street counts as walking. OTP does not count it (TemporaryFreeEdge,
  /// StreetTransitStopLink).
  final double link;

  /// Seconds needed between getting off one bus and boarding the next.
  final int transferSlack;
  final int maxRounds;

  const RouterConfig({
    this.walkSpeed = 1.33,
    this.detour = 1.287,
    this.maxAccess = 45 * 60,
    this.maxAccessStops = 500,
    this.maxTransfer = 10 * 60,
    this.maxDirectWalk = 4 * 3600,
    this.link = 0,
    this.transferSlack = 120,
    this.maxRounds = 8,
  });
}

sealed class Leg {
  final int start, end; // seconds from midnight
  const Leg(this.start, this.end);
}

/// The way a walk goes: points from its start to its end (the user's point or
/// a stop, and the points on the streets between them) and the meters walked.
class WalkPath {
  final Float64List lat, lng;
  final double meters;
  const WalkPath(this.lat, this.lng, this.meters);
}

class WalkLeg extends Leg {
  /// Stop ids, or null where the leg starts/ends at the user's point.
  final String? from, to;

  /// Stop indexes in the timetable, -1 at the user's point.
  final int fromStop, toStop;

  /// Only set by [Router.routeOptions]: [Router.route] does not need it.
  final WalkPath? path;

  const WalkLeg(
    super.start,
    super.end,
    this.from,
    this.to, {
    this.fromStop = -1,
    this.toStop = -1,
    this.path,
  });
}

class BusLeg extends Leg {
  final String line, from, to;
  final int stops;

  /// Where the ride is in the timetable: the pattern, the trip, and the
  /// positions of the boarding and alighting stops in the pattern.
  final int pattern, trip, board, alight;

  const BusLeg(
    super.start,
    super.end,
    this.line,
    this.from,
    this.to,
    this.stops, {
    this.pattern = -1,
    this.trip = -1,
    this.board = -1,
    this.alight = -1,
  });
}

class Journey {
  final int arrival;
  final List<Leg> legs;
  const Journey(this.arrival, this.legs);

  int get buses => legs.whereType<BusLeg>().length;
  int get transfers => buses == 0 ? 0 : buses - 1;
}

/// A way to reach the destination: through [stop], arriving at [arrival],
/// with the buses of [round] (and no more).
class _Cand {
  final int round, stop, arrival;
  const _Cand(this.round, this.stop, this.arrival);
}

class Router {
  final Timetable tt;
  final RouterConfig cfg;
  final StreetGraph? streets;

  // Each stop's place on the streets (null: too far from any street).
  List<Snap?>? _stopSnap;
  Walker? _wa, _wb;

  // Per stop: the (pattern, position) pairs that serve it.
  late final List<Int32List> _servingPattern;
  late final List<Int32List> _servingPos;

  // Walking transfers: CSR of (stop → [stop, seconds]).
  late final Int32List _footStart, _footTo, _footSec;

  // Grid of stops for "stops near a point".
  static const _cell = 0.01; // degrees, ~1 km
  final _grid = <int, List<int>>{};

  Router(this.tt, [this.cfg = const RouterConfig(), this.streets]) {
    final n = tt.stopCount;
    final pat = List.generate(n, (_) => <int>[]);
    final pos = List.generate(n, (_) => <int>[]);
    for (var k = 0; k < tt.patterns.length; k++) {
      final s = tt.patterns[k].stops;
      for (var i = 0; i < s.length; i++) {
        pat[s[i]].add(k);
        pos[s[i]].add(i);
      }
    }
    _servingPattern = [for (final l in pat) Int32List.fromList(l)];
    _servingPos = [for (final l in pos) Int32List.fromList(l)];

    for (var s = 0; s < n; s++) {
      _grid.putIfAbsent(_key(tt.lat[s], tt.lng[s]), () => []).add(s);
    }

    final g = streets;
    if (g != null) {
      _stopSnap = [
        for (var s = 0; s < n; s++)
          g.snap(tt.lat[s], tt.lng[s], maxOffset: 300, scale: cfg.link),
      ];
      _wa = g.walker();
      _wb = g.walker();
    }
    _buildFootpaths();
  }

  /// Walks between stops, as OTP builds them (DirectTransferGenerator with
  /// PatternConsideringNearbyStopFinder): of the stops within reach, for each
  /// line pattern only the nearest one where it can be boarded. The stop
  /// itself counts (so no walk to another stop of a pattern that already
  /// passes here), but gets no walk.
  void _buildFootpaths() {
    final n = tt.stopCount;
    final start = Int32List(n + 1);
    final to = <int>[], sec = <int>[];
    final bestFor = Int32List(tt.patterns.length)
      ..fillRange(0, tt.patterns.length, -1);
    final bestSec = Float64List(tt.patterns.length);
    for (var s = 0; s < n; s++) {
      start[s] = to.length;
      final snap = _stopSnap?[s];
      if (snap != null) _wa!.run(snap, cfg.maxTransfer);
      final touched = <int>[];
      for (final (t, d) in _near(
        tt.lat[s],
        tt.lng[s],
        cfg.maxTransfer * cfg.walkSpeed,
      )) {
        final other = _stopSnap?[t];
        final secs =
            t == s
                ? 0.0
                : snap != null && other != null
                ? _wa!.to(other)
                : d * cfg.detour / cfg.walkSpeed;
        if (secs > cfg.maxTransfer) continue;
        final ps = _servingPattern[t], ip = _servingPos[t];
        for (var j = 0; j < ps.length; j++) {
          final k = ps[j];
          // Can't board at the end.
          if (ip[j] == tt.patterns[k].length - 1) continue;
          if (bestFor[k] < 0) {
            touched.add(k);
          } else if (bestSec[k] <= secs) {
            continue;
          }
          bestFor[k] = t;
          bestSec[k] = secs;
        }
      }
      final chosen = <int, double>{};
      for (final k in touched) {
        if (bestFor[k] != s) chosen[bestFor[k]] = bestSec[k];
        bestFor[k] = -1;
      }
      for (final MapEntry(key: t, value: secs) in chosen.entries) {
        to.add(t);
        sec.add(secs.ceil());
      }
    }
    start[n] = to.length;
    _footStart = start;
    _footTo = Int32List.fromList(to);
    _footSec = Int32List.fromList(sec);
  }

  int get footpaths => _footTo.length;

  /// The walks from stop [s] to other stops: (stop, seconds).
  List<(int, int)> footpathsFrom(int s) => [
    for (var e = _footStart[s]; e < _footStart[s + 1]; e++)
      (_footTo[e], _footSec[e]),
  ];

  int _key(double lat, double lng) =>
      (lat / _cell).floor() * 100003 + (lng / _cell).floor();

  /// Seconds to walk [straight] meters (straight line) without streets.
  double _straightSec(double straight) => straight * cfg.detour / cfg.walkSpeed;

  /// The nearest stops (at most maxAccessStops) one can walk to from a point,
  /// or from them to it, within maxAccess seconds, and the point's place on
  /// the streets. With streets, [w] keeps the search (up to [limit] seconds)
  /// for the direct walk.
  (List<(int, double)>, Snap?) _reach(
    double lat,
    double lng,
    Walker? w,
    double limit,
  ) {
    final snap = w == null ? null : streets!.snap(lat, lng, scale: cfg.link);
    final out = <(int, double)>[];
    if (snap == null) {
      for (final (s, d) in _near(
        lat,
        lng,
        cfg.maxAccess * cfg.walkSpeed / cfg.detour,
      )) {
        out.add((s, _straightSec(d)));
      }
    } else {
      w!.run(snap, limit);
      for (final (s, d) in _near(lat, lng, cfg.maxAccess * cfg.walkSpeed)) {
        final ss = _stopSnap![s];
        final t = ss == null ? _straightSec(d) : w.to(ss);
        if (t <= cfg.maxAccess) out.add((s, t));
      }
    }
    if (out.length > cfg.maxAccessStops) {
      out.sort((a, b) => a.$2.compareTo(b.$2));
      out.removeRange(cfg.maxAccessStops, out.length);
    }
    return (out, snap);
  }

  /// Stops within [radius] meters (straight line) of a point, with distances.
  List<(int, double)> _near(double lat, double lng, double radius) {
    final dLat = radius / 111320,
        dLng = radius / (111320 * math.cos(lat * math.pi / 180));
    final out = <(int, double)>[];
    for (
      var a = ((lat - dLat) / _cell).floor();
      a <= ((lat + dLat) / _cell).floor();
      a++
    ) {
      for (
        var b = ((lng - dLng) / _cell).floor();
        b <= ((lng + dLng) / _cell).floor();
        b++
      ) {
        for (final s in _grid[a * 100003 + b] ?? const <int>[]) {
          final d = meters(lat, lng, tt.lat[s], tt.lng[s]);
          if (d <= radius) out.add((s, d));
        }
      }
    }
    return out;
  }

  /// The best way from a point to another leaving at [depart] (seconds from
  /// midnight), or null if there is none within the limits.
  Journey? route({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required int depart,
  }) {
    final s = _search(fromLat, fromLng, toLat, toLng, depart);
    final walk = s.walkArrival;
    if (walk != null) {
      return Journey(walk, [WalkLeg(depart, walk, null, null)]);
    }
    if (s.cands.isEmpty) return null;
    return s.build(s.cands.last);
  }

  /// Several options for a trip, as a planner shows them. One per round that
  /// arrives earlier than every option with fewer buses (and the direct walk,
  /// if it is competitive with the buses). Then the same search again from
  /// [step] seconds after the first bus of the earliest option, for later
  /// departures, up to [maxRuns] times. Options sharing their buses are listed
  /// once. Every walk has its street geometry. Sorted by arrival.
  List<Journey> routeOptions({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required int depart,
    int maxOptions = 5,
    int step = 60,
    int maxRuns = 6,
  }) {
    final out = <Journey>[];
    final seen = <String>{};
    var from = depart;
    for (var run = 0; run < maxRuns && out.length < maxOptions; run++) {
      final s = _search(fromLat, fromLng, toLat, toLng, from);
      final found = <Journey>[];
      // The walk competes with the first run's buses only: later runs have
      // no bus to beat, and would list a walk that starts later for nothing.
      final walk = s.walkArrival;
      if (walk != null && run == 0) {
        found.add(Journey(walk, [WalkLeg(from, walk, null, null)]));
      }
      final rides = <Journey>[];
      for (final c in s.cands) {
        final j = s.build(c);
        if (j != null) rides.add(j);
      }
      found.addAll(rides);
      for (final j in found) {
        if (out.length >= maxOptions) break;
        if (!seen.add(_optionKey(j))) continue;
        out.add(s.withPaths(j));
      }
      // The next run starts after the first bus of the earliest ride found.
      Journey? earliest;
      for (final j in rides) {
        if (earliest == null || j.arrival < earliest.arrival) earliest = j;
      }
      if (earliest == null) break;
      from = earliest.legs.whereType<BusLeg>().first.start + step;
    }
    out.sort(
      (a, b) =>
          a.arrival != b.arrival
              ? a.arrival.compareTo(b.arrival)
              : a.buses.compareTo(b.buses),
    );
    return out;
  }

  static String _optionKey(Journey j) =>
      j.buses == 0
          ? 'walk'
          : [
            for (final l in j.legs)
              if (l is BusLeg) '${l.line}:${l.from}>${l.to}@${l.start}',
          ].join('|');

  /// One earliest-arrival search from a point (see [route]).
  _Search _search(
    double fromLat,
    double fromLng,
    double toLat,
    double toLng,
    int depart,
  ) {
    final n = tt.stopCount;
    final rounds = cfg.maxRounds;

    final l = _Labels(rounds, n);
    final tau = l.tau, how = l.how, bus = l.bus;
    final best = Int32List(n)..fillRange(0, n, _inf);

    final straight = meters(fromLat, fromLng, toLat, toLng);

    final egress = <int, int>{}; // stop → seconds to the destination
    final (toStops, toSnap) = _reach(toLat, toLng, _wb, cfg.maxAccess);
    for (final (s, t) in toStops) {
      egress[s] = t.ceil();
    }
    final (fromStops, fromSnap) = _reach(fromLat, fromLng, _wa, cfg.maxAccess);

    // The arrival by the best option so far: later rounds must beat it.
    var bound = _inf;
    final cands = <_Cand>[];

    var marked = <int>[];
    for (final (s, secs) in fromStops) {
      final t = depart + secs.ceil();
      tau[0][s] = t;
      best[s] = t;
      how[0][s] = _byAccess;
      marked.add(s);
    }

    final queue = Int32List(tt.patterns.length);

    for (var k = 1; k <= rounds && marked.isNotEmpty; k++) {
      tau[k].setAll(0, tau[k - 1]);
      final prev = tau[k - 1], cur = tau[k], kbus = bus[k];

      // Earliest marked position in each pattern.
      queue.fillRange(0, queue.length, -1);
      final touched = <int>[];
      for (final s in marked) {
        final ps = _servingPattern[s], ip = _servingPos[s];
        for (var j = 0; j < ps.length; j++) {
          if (queue[ps[j]] < 0) {
            touched.add(ps[j]);
            queue[ps[j]] = ip[j];
          } else if (ip[j] < queue[ps[j]]) {
            queue[ps[j]] = ip[j];
          }
        }
      }

      final improved = <int>[];
      final slack = k > 1 ? cfg.transferSlack : 0;
      for (final pi in touched) {
        final p = tt.patterns[pi];
        final len = p.length;
        var trip = -1, boardAt = 0;
        for (var i = queue[pi]; i < len; i++) {
          final s = p.stops[i];
          if (trip >= 0) {
            final a = p.arr[trip * len + i];
            if (a < best[s] && a < bound) {
              best[s] = a;
              cur[s] = a;
              how[k][s] = _byBus;
              kbus[s] = a;
              l.busPattern[k][s] = pi;
              l.busTrip[k][s] = trip;
              l.busBoard[k][s] = boardAt;
              improved.add(s);
            }
          }
          // Can we board here (earlier than the trip we are on)?
          final ready = prev[s] == _inf ? _inf : prev[s] + slack;
          if (ready < _inf) {
            final t = _firstTrip(p, i, ready, trip < 0 ? p.trips : trip);
            if (t >= 0) {
              trip = t;
              boardAt = i;
            }
          }
        }
      }

      // Walking between stops, from where a bus just left us.
      final all = List<int>.of(improved);
      for (final s in improved) {
        final t0 = kbus[s];
        for (var e = _footStart[s]; e < _footStart[s + 1]; e++) {
          final t = _footTo[e];
          final a = t0 + _footSec[e];
          if (a < best[t] && a < bound) {
            best[t] = a;
            cur[t] = a;
            how[k][t] = _byWalk;
            l.walkedFrom[k][t] = s;
            all.add(t);
          }
        }
      }

      // The best arrival at the destination through a stop of this round.
      var roundArr = _inf, roundStop = -1;
      for (final s in all) {
        final e = egress[s];
        if (e == null) continue;
        final t = tau[k][s] + e;
        if (t < roundArr) {
          roundArr = t;
          roundStop = s;
        }
      }
      if (roundStop >= 0 && roundArr < bound) {
        bound = roundArr;
        cands.add(_Cand(k, roundStop, roundArr));
      }
      marked = all;
    }

    // Walking all the way, if it can still beat the buses (it can't be
    // faster than the straight line).
    int? walkArrival;
    final directLimit = math.min(
      cfg.maxDirectWalk,
      (bound - depart).toDouble(),
    );
    if (straight / cfg.walkSpeed < directLimit) {
      double t;
      if (fromSnap != null && toSnap != null) {
        _wa!.run(fromSnap, directLimit);
        t = _wa!.to(toSnap);
      } else {
        t = _straightSec(straight);
      }
      if (t <= directLimit && depart + t.ceil() <= bound) {
        walkArrival = depart + t.ceil();
      }
    }

    return _Search(
      this,
      depart: depart,
      from: (fromLat, fromLng),
      to: (toLat, toLng),
      fromSnap: fromSnap,
      toSnap: toSnap,
      cands: cands,
      walkArrival: walkArrival,
      labels: l,
    );
  }

  /// The first trip (index below [limit]) leaving position [i] at or after
  /// [ready]; -1 if none is earlier than the current one.
  int _firstTrip(Pattern p, int i, int ready, int limit) {
    final len = p.length;
    var lo = 0, hi = limit; // search in [0, limit)
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (p.dep[mid * len + i] >= ready) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo < limit ? lo : -1;
  }
}

const _inf = 1 << 30;

// How a stop was reached in a round (_Labels.how).
const _inherited = 0; // as in the round before
const _byBus = 1;
const _byWalk = 2; // from another stop, after a bus (_Labels.walkedFrom)
const _byAccess = 3; // walking from the origin

/// The labels of a search, per round k: the best arrival at each stop with at
/// most k buses ([tau]) and how it was reached ([how]). The arrival *by bus*
/// is kept apart ([bus], with its trip): walks to other stops start from it,
/// even when a walk then reaches the same stop earlier.
class _Labels {
  final List<Int32List> tau, bus, walkedFrom, busPattern, busTrip, busBoard;
  final List<Uint8List> how;

  _Labels(int rounds, int n)
    : tau = _rows(rounds, n, _inf),
      bus = _rows(rounds, n, _inf),
      walkedFrom = _rows(rounds, n, 0),
      busPattern = _rows(rounds, n, 0),
      busTrip = _rows(rounds, n, 0),
      busBoard = _rows(rounds, n, 0),
      how = List.generate(rounds + 1, (_) => Uint8List(n));

  static List<Int32List> _rows(int rounds, int n, int fill) =>
      List.generate(rounds + 1, (_) => Int32List(n)..fillRange(0, n, fill));
}

/// Distance in meters between two points (equirectangular: fine for a city).
double meters(double lat1, double lng1, double lat2, double lng2) {
  const k = 111320.0;
  final dy = (lat2 - lat1) * k;
  final dx = (lng2 - lng1) * k * math.cos((lat1 + lat2) * math.pi / 360);
  return math.sqrt(dx * dx + dy * dy);
}

/// The result of one search, with what is needed to build its journeys.
class _Search {
  final Router r;
  final int depart;
  final (double, double) from, to;
  final Snap? fromSnap, toSnap;

  /// The rounds that improved the destination's arrival, fewest buses first.
  final List<_Cand> cands;

  /// Arrival by walking all the way, if that beats every ride.
  final int? walkArrival;

  final _Labels labels;

  _Search(
    this.r, {
    required this.depart,
    required this.from,
    required this.to,
    required this.fromSnap,
    required this.toSnap,
    required this.cands,
    required this.walkArrival,
    required this.labels,
  });

  /// The journey of candidate [c] (its walks have no geometry yet).
  Journey? build(_Cand c) {
    final tt = r.tt;
    final l = labels, tau = l.tau, how = l.how, bus = l.bus;
    final legs = <Leg>[
      WalkLeg(
        tau[c.round][c.stop],
        c.arrival,
        tt.stopIds[c.stop],
        null,
        fromStop: c.stop,
      ),
    ];
    var k = c.round, s = c.stop;

    // The bus that reached s in round k; continues from where it was boarded.
    void busLeg() {
      final pattern = l.busPattern[k][s];
      final p = tt.patterns[pattern];
      final len = p.length, trip = l.busTrip[k][s], at = l.busBoard[k][s];
      var alight = at;
      for (var i = at + 1; i < len; i++) {
        if (p.stops[i] == s && p.arr[trip * len + i] == bus[k][s]) {
          alight = i;
          break;
        }
      }
      legs.add(
        BusLeg(
          p.dep[trip * len + at],
          p.arr[trip * len + alight],
          tt.routes[p.route],
          tt.stopIds[p.stops[at]],
          tt.stopIds[s],
          alight - at,
          pattern: pattern,
          trip: trip,
          board: at,
          alight: alight,
        ),
      );
      s = p.stops[at];
      k--;
    }

    while (k >= 0) {
      final h = how[k][s];
      if (h == _inherited) {
        k--;
      } else if (h == _byAccess) {
        legs.add(WalkLeg(depart, tau[0][s], null, tt.stopIds[s], toStop: s));
        return Journey(c.arrival, legs.reversed.toList());
      } else if (h == _byWalk) {
        final from = l.walkedFrom[k][s];
        legs.add(
          WalkLeg(
            bus[k][from],
            tau[k][s],
            tt.stopIds[from],
            tt.stopIds[s],
            fromStop: from,
            toStop: s,
          ),
        );
        s = from;
        busLeg();
      } else {
        busLeg();
      }
    }
    return null;
  }

  /// [j] with the street geometry of each of its walks.
  Journey withPaths(Journey j) =>
      Journey(j.arrival, [for (final l in j.legs) l is WalkLeg ? _walk(l) : l]);

  WalkLeg _walk(WalkLeg leg) {
    final tt = r.tt;
    final a = leg.fromStop, b = leg.toStop;
    final alat = a < 0 ? from.$1 : tt.lat[a],
        alng = a < 0 ? from.$2 : tt.lng[a];
    final blat = b < 0 ? to.$1 : tt.lat[b], blng = b < 0 ? to.$2 : tt.lng[b];
    final aSnap = a < 0 ? fromSnap : r._stopSnap?[a];
    final bSnap = b < 0 ? toSnap : r._stopSnap?[b];
    final limit = (leg.end - leg.start + 5).toDouble();

    StreetPath? sp;
    var reversed = false;
    if (aSnap != null && bSnap != null) {
      if (a < 0) {
        r._wa!.run(aSnap, limit);
        sp = r._wa!.pathTo(bSnap);
      } else if (b < 0) {
        // Egress: walked from the destination, so read the path backwards.
        r._wb!.run(bSnap, limit);
        sp = r._wb!.pathTo(aSnap);
        reversed = true;
      } else {
        r._wa!.run(aSnap, limit);
        sp = r._wa!.pathTo(bSnap);
      }
    }
    if (sp == null) {
      final straightPath = WalkPath(
        Float64List.fromList([alat, blat]),
        Float64List.fromList([alng, blng]),
        meters(alat, alng, blat, blng) * r.cfg.detour,
      );
      return WalkLeg(
        leg.start,
        leg.end,
        leg.from,
        leg.to,
        fromStop: a,
        toStop: b,
        path: straightPath,
      );
    }
    final n = sp.lat.length;
    final lat = Float64List(n + 2), lng = Float64List(n + 2);
    lat[0] = alat;
    lng[0] = alng;
    lat[n + 1] = blat;
    lng[n + 1] = blng;
    for (var i = 0; i < n; i++) {
      final j = reversed ? n - 1 - i : i;
      lat[i + 1] = sp.lat[j];
      lng[i + 1] = sp.lng[j];
    }
    final total =
        meters(alat, alng, lat[1], lng[1]) +
        sp.meters +
        meters(lat[n], lng[n], blat, blng);
    return WalkLeg(
      leg.start,
      leg.end,
      leg.from,
      leg.to,
      fromStop: a,
      toStop: b,
      path: WalkPath(lat, lng, total),
    );
  }
}
