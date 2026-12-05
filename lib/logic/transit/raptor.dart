// Earliest-arrival trip planner over a [Timetable] (RAPTOR, Delling et al.):
// round k finds everywhere you can get using k buses, scanning each pattern
// once. No server. Walking goes over the [StreetGraph] when there is one,
// and otherwise is the straight line times a detour factor.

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

  /// Longest walk (meters along the streets) from the origin to a first stop,
  /// from a last stop to the destination, and between two stops. OTP walks up
  /// to 45 minutes to reach a stop; 3 km covered almost all of its trips.
  final double maxAccess;
  final double maxTransfer;

  /// Longest walk with no bus at all.
  final double maxDirectWalk;

  /// How much of the straight link between a point (the user, a stop) and its
  /// street counts as walking. OTP leaves most of it out; 0.5 matched OTP best
  /// without arriving earlier than it (docs/planner.md).
  final double link;

  /// Seconds needed between getting off one bus and boarding the next.
  final int transferSlack;
  final int maxRounds;

  const RouterConfig({
    this.walkSpeed = 1.33,
    this.detour = 1.287,
    this.maxAccess = 3000,
    this.maxTransfer = 800,
    this.maxDirectWalk = 6000,
    this.link = 0.5,
    this.transferSlack = 120,
    this.maxRounds = 5,
  });
}

sealed class Leg {
  final int start, end; // seconds from midnight
  const Leg(this.start, this.end);
}

class WalkLeg extends Leg {
  /// Stop ids, or null where the leg starts/ends at the user's point.
  final String? from, to;
  const WalkLeg(super.start, super.end, this.from, this.to);
}

class BusLeg extends Leg {
  final String line, from, to;
  final int stops;
  const BusLeg(super.start, super.end, this.line, this.from, this.to, this.stops);
}

class Journey {
  final int arrival;
  final List<Leg> legs;
  const Journey(this.arrival, this.legs);

  int get buses => legs.whereType<BusLeg>().length;
  int get transfers => buses == 0 ? 0 : buses - 1;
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
      _stopSnap = [for (var s = 0; s < n; s++) g.snap(tt.lat[s], tt.lng[s], maxOffset: 300, scale: cfg.link)];
      _wa = g.walker();
      _wb = g.walker();
    }

    final start = Int32List(n + 1);
    final to = <int>[], sec = <int>[];
    for (var s = 0; s < n; s++) {
      start[s] = to.length;
      final snap = _stopSnap?[s];
      if (snap != null) _wa!.run(snap, cfg.maxTransfer);
      for (final (t, d) in _near(tt.lat[s], tt.lng[s], cfg.maxTransfer)) {
        if (t == s) continue;
        final other = _stopSnap?[t];
        final m = snap != null && other != null ? _wa!.to(other) : d * cfg.detour;
        if (m <= cfg.maxTransfer) {
          to.add(t);
          sec.add(_walk(m));
        }
      }
    }
    start[n] = to.length;
    _footStart = start;
    _footTo = Int32List.fromList(to);
    _footSec = Int32List.fromList(sec);
  }

  int get footpaths => _footTo.length;

  int _key(double lat, double lng) =>
      (lat / _cell).floor() * 100003 + (lng / _cell).floor();

  /// Seconds to walk [m] meters.
  int _walk(double m) => (m / cfg.walkSpeed).ceil();

  /// Stops one can walk to from a point (or from them to it) within
  /// maxAccess, with walking meters, and the point's place on the streets.
  /// With streets, [w] keeps the search (up to [limit]) for the direct walk.
  (List<(int, double)>, Snap?) _reach(double lat, double lng, Walker? w, double limit) {
    final snap = w == null ? null : streets!.snap(lat, lng, scale: cfg.link);
    if (snap == null) {
      return (
        [for (final (s, d) in _near(lat, lng, cfg.maxAccess / cfg.detour)) (s, d * cfg.detour)],
        null,
      );
    }
    w!.run(snap, limit);
    final out = <(int, double)>[];
    for (final (s, d) in _near(lat, lng, cfg.maxAccess)) {
      final ss = _stopSnap![s];
      final m = ss == null ? d * cfg.detour : w.to(ss);
      if (m <= cfg.maxAccess) out.add((s, m));
    }
    return (out, snap);
  }

  /// Stops within [radius] meters (straight line) of a point, with distances.
  List<(int, double)> _near(double lat, double lng, double radius) {
    final dLat = radius / 111320, dLng = radius / (111320 * math.cos(lat * math.pi / 180));
    final out = <(int, double)>[];
    for (var a = ((lat - dLat) / _cell).floor(); a <= ((lat + dLat) / _cell).floor(); a++) {
      for (var b = ((lng - dLng) / _cell).floor(); b <= ((lng + dLng) / _cell).floor(); b++) {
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
    final n = tt.stopCount;
    const inf = 1 << 30;
    final rounds = cfg.maxRounds;

    // Per round k: the best arrival at each stop with at most k buses (tau)
    // and how it was reached: 0 = same as round k-1, 1 = bus, 2 = walking from
    // another stop (pa), 3 = walking from the origin. The arrival *by bus* is
    // kept apart (bus, with its trip in bpa/bpb/bpc): walks to other stops
    // start from it, even when a walk then reaches this stop earlier.
    final tau = List.generate(rounds + 1, (_) => Int32List(n)..fillRange(0, n, inf));
    final how = List.generate(rounds + 1, (_) => Uint8List(n));
    final pa = List.generate(rounds + 1, (_) => Int32List(n)); // walked from stop
    final bus = List.generate(rounds + 1, (_) => Int32List(n)..fillRange(0, n, inf));
    final bpa = List.generate(rounds + 1, (_) => Int32List(n)); // pattern
    final bpb = List.generate(rounds + 1, (_) => Int32List(n)); // trip
    final bpc = List.generate(rounds + 1, (_) => Int32List(n)); // boarding position
    final best = Int32List(n)..fillRange(0, n, inf);

    final straight = meters(fromLat, fromLng, toLat, toLng);
    final walkable = straight <= cfg.maxDirectWalk;

    final egress = <int, int>{}; // stop → seconds to the destination
    final (toStops, toSnap) = _reach(toLat, toLng, _wb, cfg.maxAccess);
    for (final (s, m) in toStops) {
      egress[s] = _walk(m);
    }
    // The origin's search also reaches the destination, if it is walkable.
    final (fromStops, fromSnap) = _reach(
      fromLat,
      fromLng,
      _wa,
      walkable ? math.max(cfg.maxAccess, math.min(cfg.maxDirectWalk, straight * 2)) : cfg.maxAccess,
    );

    var bound = inf;
    var bestRound = -1, bestStop = -1;
    var direct = false;
    if (walkable) {
      final m = fromSnap != null && toSnap != null ? _wa!.to(toSnap) : straight * cfg.detour;
      if (m <= cfg.maxDirectWalk) {
        bound = depart + _walk(m);
        direct = true;
      }
    }

    var marked = <int>[];
    for (final (s, d) in fromStops) {
      final t = depart + _walk(d);
      tau[0][s] = t;
      best[s] = t;
      how[0][s] = 3;
      marked.add(s);
    }

    void checkEgress(int k, int s) {
      final e = egress[s];
      if (e == null) return;
      final t = tau[k][s] + e;
      if (t < bound) {
        bound = t;
        bestRound = k;
        bestStop = s;
        direct = false;
      }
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
      for (final k2 in touched) {
        final p = tt.patterns[k2];
        final len = p.length;
        var trip = -1, boardAt = 0;
        for (var i = queue[k2]; i < len; i++) {
          final s = p.stops[i];
          if (trip >= 0) {
            final a = p.arr[trip * len + i];
            if (a < best[s] && a < bound) {
              best[s] = a;
              cur[s] = a;
              how[k][s] = 1;
              kbus[s] = a;
              bpa[k][s] = k2;
              bpb[k][s] = trip;
              bpc[k][s] = boardAt;
              improved.add(s);
            }
          }
          // Can we board here (earlier than the trip we are on)?
          final ready = prev[s] == inf ? inf : prev[s] + slack;
          if (ready < inf) {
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
            how[k][t] = 2;
            pa[k][t] = s;
            all.add(t);
          }
        }
      }

      for (final s in all) {
        checkEgress(k, s);
      }
      marked = all;
    }

    if (direct) {
      final t = bound;
      return Journey(t, [WalkLeg(depart, t, null, null)]);
    }
    if (bestStop < 0) return null;

    // Back from the last stop to the origin.
    final legs = <Leg>[];
    legs.add(WalkLeg(tau[bestRound][bestStop], bound, tt.stopIds[bestStop], null));
    var k = bestRound, s = bestStop;

    // The bus that reached s in round k; continues from where it was boarded.
    void busLeg() {
      final p = tt.patterns[bpa[k][s]];
      final len = p.length, trip = bpb[k][s], at = bpc[k][s];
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
        ),
      );
      s = p.stops[at];
      k--;
    }

    while (k >= 0) {
      final h = how[k][s];
      if (h == 0) {
        k--;
      } else if (h == 3) {
        legs.add(WalkLeg(depart, tau[0][s], null, tt.stopIds[s]));
        return Journey(bound, legs.reversed.toList());
      } else if (h == 2) {
        final from = pa[k][s];
        legs.add(WalkLeg(bus[k][from], tau[k][s], tt.stopIds[from], tt.stopIds[s]));
        s = from;
        busLeg();
      } else {
        busLeg();
      }
    }
    return null;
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

/// Distance in meters between two points (equirectangular: fine for a city).
double meters(double lat1, double lng1, double lat2, double lng2) {
  const k = 111320.0;
  final dy = (lat2 - lat1) * k;
  final dx = (lng2 - lng1) * k * math.cos((lat1 + lat2) * math.pi / 360);
  return math.sqrt(dx * dx + dy * dy);
}
