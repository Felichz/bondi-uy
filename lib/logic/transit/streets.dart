// The walkable streets of the area, small enough to ship to a phone, and
// walking times over them computed the way OpenTripPlanner 2.7 does
// (docs/planner.md, "Cómo camina OTP"):
//
// - a point (the user, a stop) is attached to the nearest street for free;
// - a street takes length / walk speed (stairs, three times as long);
// - at an intersection, turning costs (angle / 20) / walk speed seconds, plus
//   15 s with a pedestrian traffic light;
// - you can't go back along the street you came by.
//
// Nodes are OTP's intersections ("real" nodes) plus the points needed to
// follow a curved street within 4 m ("shape" nodes, where nothing is paid).

import 'dart:math' as math;
import 'dart:typed_data';

class StreetGraph {
  /// Node flags.
  static const real = 1, signals = 2;

  /// Edge flags.
  static const steps = 1;

  /// Node coordinates in degrees.
  final Float64List lat, lng;

  /// Undirected edges: ends and length in meters.
  final Int32List eu, ev;
  final Float32List elen;
  final Uint8List nodeFlags, edgeFlags;

  // Adjacency (CSR, both directions): node → [edge].
  late final Int32List _start, _edge;

  // For each edge and direction (2e from eu, 2e+1 from ev): the bearing at
  // the start and at the end of the street it begins (up to the next real
  // node), in OTP's whole degrees (OTP keeps them in a byte).
  late final Int16List _first, _last;

  // Grid of edges for snapping.
  static const _cell = 0.002; // degrees, ~200 m
  final _grid = <int, List<int>>{};

  StreetGraph(
    this.lat,
    this.lng,
    this.eu,
    this.ev,
    this.elen, {
    Uint8List? nodeFlags,
    Uint8List? edgeFlags,
  }) : nodeFlags =
           nodeFlags ?? (Uint8List(lat.length)..fillRange(0, lat.length, real)),
       edgeFlags = edgeFlags ?? Uint8List(eu.length) {
    final n = lat.length;
    final deg = Int32List(n + 1);
    for (var e = 0; e < eu.length; e++) {
      deg[eu[e]]++;
      deg[ev[e]]++;
    }
    _start = Int32List(n + 1);
    for (var i = 0; i < n; i++) {
      _start[i + 1] = _start[i] + deg[i];
    }
    _edge = Int32List(_start[n]);
    final fill = Int32List.fromList(_start.sublist(0, n));
    for (var e = 0; e < eu.length; e++) {
      _edge[fill[eu[e]]++] = e;
      _edge[fill[ev[e]]++] = e;
    }
    for (var e = 0; e < eu.length; e++) {
      final a = eu[e], b = ev[e];
      final la0 = _k(math.min(lat[a], lat[b])),
          la1 = _k(math.max(lat[a], lat[b]));
      final lo0 = _k(math.min(lng[a], lng[b])),
          lo1 = _k(math.max(lng[a], lng[b]));
      for (var x = la0; x <= la1; x++) {
        for (var y = lo0; y <= lo1; y++) {
          _grid.putIfAbsent(x * 100003 + y, () => []).add(e);
        }
      }
    }
    _first = Int16List(eu.length * 2);
    _last = Int16List(eu.length * 2);
    for (var e = 0; e < eu.length; e++) {
      for (var d = 0; d < 2; d++) {
        final pts = _chain(e, d == 0 ? eu[e] : ev[e]);
        _first[2 * e + d] = _firstAngle(pts);
        _last[2 * e + d] = _lastAngle(pts);
      }
    }
  }

  int get nodeCount => lat.length;
  int get edgeCount => eu.length;

  bool isReal(int v) => nodeFlags[v] & real != 0;

  static int _k(double deg) => (deg / _cell).floor();

  int _other(int e, int v) => eu[e] == v ? ev[e] : eu[e];

  int _degree(int v) => _start[v + 1] - _start[v];

  /// Nodes of the street that starts at [from] along [e], up to the next
  /// real node (or a dead end).
  List<int> _chain(int e, int from) {
    final pts = [from];
    var v = from, edge = e;
    for (var guard = 0; guard < 10000; guard++) {
      v = _other(edge, v);
      pts.add(v);
      if (isReal(v) || _degree(v) != 2 || v == from) break;
      final a = _edge[_start[v]], b = _edge[_start[v] + 1];
      edge = a == edge ? b : a;
    }
    return pts;
  }

  // OTP's DirectionUtils: the first (last) segment, extended until it is at
  // least 10 m long; azimuth from north, clockwise.
  int _firstAngle(List<int> p) {
    final a = p[0];
    var b = p[1], i = 2;
    while (_fast(a, b) < 10 && i < p.length) {
      b = p[i++];
    }
    return _quantize(_azimuth(a, b));
  }

  int _lastAngle(List<int> p) {
    final b = p[p.length - 1];
    var a = p[p.length - 2], i = p.length - 3;
    while (_fast(a, b) < 10 && i >= 0) {
      a = p[i--];
    }
    return _quantize(_azimuth(a, b));
  }

  double _fast(int a, int b) => _metersBetween(lat[a], lng[a], lat[b], lng[b]);

  double _azimuth(int a, int b) {
    final cosLat = math.cos((lat[a] + lat[b]) / 2 * math.pi / 180);
    final dy = lat[b] - lat[a], dx = (lng[b] - lng[a]) * cosLat;
    if (dx.abs() < 1e-10 && dy.abs() < 1e-10) return 180;
    return math.atan2(dx, dy) * 180 / math.pi;
  }

  /// OTP stores an angle in a signed byte (360/256 degrees) and reads it back
  /// as whole degrees.
  static int _quantize(double degrees) {
    var q = ((degrees * 128 / 180).round() + 128) & 0xff;
    if (q >= 128) q -= 256;
    return (q * 180 / 128).round();
  }

  /// Seconds to turn at real node [v] from a street that started with
  /// bearing [cameFirst] onto the street that ends with bearing [goesLast]
  /// (OTP compares those two, not the bearings at the node itself).
  double turn(int v, int cameFirst, int goesLast, double speed) {
    final light = nodeFlags[v] & signals != 0;
    if (_degree(v) == 1 && !light) return 0; // OTP's "free flowing"
    var d = (goesLast - cameFirst).abs();
    if (d > 180) d = 360 - d;
    return d / 20 / speed + (light ? 15 : 0);
  }

  /// Seconds to walk [meters] of edge [e].
  double walkTime(int e, double meters, double speed) =>
      edgeFlags[e] & steps != 0 ? meters * 3 / speed : meters / speed;

  /// The nearest piece of street within [maxOffset] meters, or null. The
  /// straight link to it counts [scale] times its length (OTP: 0).
  Snap? snap(
    double plat,
    double plng, {
    double maxOffset = 400,
    double scale = 1,
  }) {
    final kx = math.cos(plat * math.pi / 180) * 111320;
    const ky = 111320.0;
    Snap? best;
    var bestOff = maxOffset;
    final cx = _k(plat), cy = _k(plng);
    final rings = (maxOffset / 180).ceil() + 1;
    for (var r = 0; r <= rings; r++) {
      // Once something was found, one more ring is enough.
      if (best != null && (r - 1) * _cell * math.min(kx, ky) > bestOff) break;
      for (var x = cx - r; x <= cx + r; x++) {
        for (var y = cy - r; y <= cy + r; y++) {
          if ((x - cx).abs() != r && (y - cy).abs() != r) continue;
          for (final e in _grid[x * 100003 + y] ?? const <int>[]) {
            final a = eu[e], b = ev[e];
            final ax = (lng[a] - plng) * kx, ay = (lat[a] - plat) * ky;
            final bx = (lng[b] - plng) * kx, by = (lat[b] - plat) * ky;
            final dx = bx - ax, dy = by - ay;
            final l2 = dx * dx + dy * dy;
            var t = l2 == 0 ? 0.0 : -(ax * dx + ay * dy) / l2;
            if (t < 0) t = 0;
            if (t > 1) t = 1;
            final px = ax + t * dx, py = ay + t * dy;
            final off = math.sqrt(px * px + py * py);
            if (off < bestOff || (best == null && off <= bestOff)) {
              bestOff = off;
              best = Snap(e, t * elen[e], off);
            }
          }
        }
      }
    }
    return best == null || scale == 1
        ? best
        : Snap(best.edge, best.pos, best.offset * scale);
  }

  /// A reusable search workspace (not thread safe; one per isolate).
  Walker walker([double speed = 1.33]) => Walker._(this, speed);

  /// Where a snapped point is, in degrees.
  (double, double) pointAt(Snap s) {
    final a = eu[s.edge], b = ev[s.edge];
    final t = elen[s.edge] > 0 ? s.pos / elen[s.edge] : 0.0;
    return (lat[a] + (lat[b] - lat[a]) * t, lng[a] + (lng[b] - lng[a]) * t);
  }

  // --- wire format -------------------------------------------------------

  static const _magic = 0x53545233; // "STR3"

  /// Nodes as coordinate deltas (1e-5 degrees, about a meter); for each node
  /// its edges to higher-numbered nodes: (target delta, meters × 2 + steps);
  /// then the shape nodes and the nodes with signals, as delta lists.
  Uint8List encode() {
    final w = _W();
    w.u32(_magic);
    final n = nodeCount;
    w.uv(n);
    var pla = 0, plo = 0;
    for (var i = 0; i < n; i++) {
      final la = (lat[i] * 1e5).round(), lo = (lng[i] * 1e5).round();
      w.sv(la - pla);
      w.sv(lo - plo);
      pla = la;
      plo = lo;
    }
    final out = List.generate(n, (_) => <int>[]);
    for (var e = 0; e < eu.length; e++) {
      out[math.min(eu[e], ev[e])].add(e);
    }
    for (var a = 0; a < n; a++) {
      w.uv(out[a].length);
      for (final e in out[a]) {
        w.uv(_other(e, a) - a);
        w.uv(elen[e].round() * 2 + (edgeFlags[e] & steps));
      }
    }
    void list(bool Function(int) f) {
      final l = [
        for (var i = 0; i < n; i++)
          if (f(i)) i,
      ];
      w.uv(l.length);
      var prev = 0;
      for (final i in l) {
        w.uv(i - prev);
        prev = i;
      }
    }

    list((i) => !isReal(i));
    list((i) => nodeFlags[i] & signals != 0);
    return w.bytes();
  }

  static StreetGraph decode(Uint8List data) {
    final r = _R(data);
    if (r.u32() != _magic) throw const FormatException('not a street graph');
    final n = r.uv();
    final lat = Float64List(n), lng = Float64List(n);
    var la = 0, lo = 0;
    for (var i = 0; i < n; i++) {
      la += r.sv();
      lo += r.sv();
      lat[i] = la / 1e5;
      lng[i] = lo / 1e5;
    }
    final eu = <int>[], ev = <int>[], len = <double>[], ef = <int>[];
    for (var a = 0; a < n; a++) {
      for (var c = r.uv(); c > 0; c--) {
        eu.add(a);
        ev.add(a + r.uv());
        final v = r.uv();
        len.add((v >> 1).toDouble());
        ef.add(v & 1);
      }
    }
    final flags = Uint8List(n)..fillRange(0, n, real);
    var i = 0;
    for (var c = r.uv(); c > 0; c--) {
      i += r.uv();
      flags[i] &= ~real;
    }
    i = 0;
    for (var c = r.uv(); c > 0; c--) {
      i += r.uv();
      flags[i] |= signals;
    }
    return StreetGraph(
      lat,
      lng,
      Int32List.fromList(eu),
      Int32List.fromList(ev),
      Float32List.fromList(len),
      nodeFlags: flags,
      edgeFlags: Uint8List.fromList(ef),
    );
  }
}

/// A point attached to a street: edge, meters from the edge's first end, and
/// the (scaled) straight distance from the point to the street.
class Snap {
  final int edge;
  final double pos, offset;
  const Snap(this.edge, this.pos, this.offset);
}

/// A walk over the streets between two snapped points: the points on the
/// streets, both ends included, and the meters walked along them.
class StreetPath {
  final Float64List lat, lng;
  final double meters;
  const StreetPath._(this.lat, this.lng, this.meters);
}

/// Walking times (seconds) from one point, by Dijkstra over the streets.
class Walker {
  final StreetGraph g;
  final double speed;
  final Float64List _dist;
  final Int16List _ang; // bearing where the street being walked started
  final Int32List _pred; // edge we arrived by
  final Uint8List _root; // 1: reached straight from the origin point
  final _touched = <int>[];
  Snap? _from;
  double _limit = 0;

  // Binary heap of (seconds, node), with lazy deletion.
  final _hd = <double>[];
  final _hn = <int>[];

  Walker._(this.g, this.speed)
    : _dist = Float64List(g.nodeCount)
        ..fillRange(0, g.nodeCount, double.infinity),
      _ang = Int16List(g.nodeCount),
      _pred = Int32List(g.nodeCount),
      _root = Uint8List(g.nodeCount);

  /// Walking times from [from] to every node within [limit] seconds.
  void run(Snap from, double limit) {
    for (final i in _touched) {
      _dist[i] = double.infinity;
    }
    _touched.clear();
    _hd.clear();
    _hn.clear();
    _from = from;
    _limit = limit;
    final e = from.edge, link = from.offset / speed;
    // Along the street the point is on, towards each end.
    _relax(
      g.eu[e],
      link + g.walkTime(e, from.pos, speed),
      g._first[2 * e + 1],
      e,
      true,
    );
    _relax(
      g.ev[e],
      link + g.walkTime(e, g.elen[e] - from.pos, speed),
      g._first[2 * e],
      e,
      true,
    );
    while (_hn.isNotEmpty) {
      final d = _hd[0], u = _hn[0];
      _pop();
      if (d > _dist[u] || d > limit) continue;
      final realU = g.isReal(u);
      for (var k = g._start[u]; k < g._start[u + 1]; k++) {
        final ed = g._edge[k];
        if (ed == _pred[u]) continue; // no going back the same way
        final dir = g.eu[ed] == u ? 0 : 1;
        final v = dir == 0 ? g.ev[ed] : g.eu[ed];
        var nd = d + g.walkTime(ed, g.elen[ed], speed);
        if (realU) nd += g.turn(u, _ang[u], g._last[2 * ed + dir], speed);
        if (nd <= limit) {
          _relax(v, nd, realU ? g._first[2 * ed + dir] : _ang[u], ed, false);
        }
      }
    }
  }

  /// Walking seconds from the last [run]'s origin to [to] (infinity if it is
  /// beyond the limit).
  double to(Snap to) {
    final d = _arrival(to).$1;
    return d <= _limit ? d : double.infinity;
  }

  /// The streets walked from the last [run]'s origin to [to] (the route [to]
  /// measures), or null if it is beyond the limit.
  StreetPath? pathTo(Snap to) {
    final (secs, via) = _arrival(to);
    if (secs > _limit) return null;
    final f = _from!;
    final (flat, flng) = g.pointAt(f);
    final (tlat, tlng) = g.pointAt(to);
    if (via < 0) {
      return StreetPath._(
        Float64List.fromList([flat, tlat]),
        Float64List.fromList([flng, tlng]),
        (f.pos - to.pos).abs(),
      );
    }
    // Back from the node [via] to the node where the origin's street was left.
    final nodes = <int>[via];
    var meters = 0.0, u = via;
    while (_root[u] == 0) {
      final e = _pred[u];
      meters += g.elen[e];
      u = g._other(e, u);
      nodes.add(u);
    }
    meters += g.eu[f.edge] == u ? f.pos : g.elen[f.edge] - f.pos;
    meters += g.eu[to.edge] == via ? to.pos : g.elen[to.edge] - to.pos;
    final lat = Float64List(nodes.length + 2),
        lng = Float64List(nodes.length + 2);
    lat[0] = flat;
    lng[0] = flng;
    for (var i = 0; i < nodes.length; i++) {
      lat[i + 1] = g.lat[nodes[nodes.length - 1 - i]];
      lng[i + 1] = g.lng[nodes[nodes.length - 1 - i]];
    }
    lat[nodes.length + 1] = tlat;
    lng[nodes.length + 1] = tlng;
    return StreetPath._(lat, lng, meters);
  }

  /// Seconds from the origin to [to] (the last link included), and the node
  /// the target's street is entered by (-1: the point is on the origin's own
  /// street and walked directly).
  (double, int) _arrival(Snap to) {
    final e = to.edge;
    var d = double.infinity, via = -1;
    // Into the edge from either end (unless we came along it: then the other
    // end is the one that passes by the point first).
    for (var dir = 0; dir < 2; dir++) {
      final u = dir == 0 ? g.eu[e] : g.ev[e];
      if (_dist[u] == double.infinity || _pred[u] == e) continue;
      final part = dir == 0 ? to.pos : g.elen[e] - to.pos;
      var t = _dist[u] + g.walkTime(e, part, speed);
      if (g.isReal(u)) t += g.turn(u, _ang[u], g._last[2 * e + dir], speed);
      if (t < d) {
        d = t;
        via = u;
      }
    }
    final f = _from!;
    if (f.edge == e) {
      final direct =
          f.offset / speed + g.walkTime(e, (f.pos - to.pos).abs(), speed);
      if (direct < d) {
        d = direct;
        via = -1;
      }
    }
    return (d + to.offset / speed, via);
  }

  void _relax(int v, double d, int ang, int pred, bool root) {
    if (d >= _dist[v]) return;
    if (_dist[v] == double.infinity) _touched.add(v);
    _dist[v] = d;
    _ang[v] = ang;
    _pred[v] = pred;
    _root[v] = root ? 1 : 0;
    _push(d, v);
  }

  void _push(double d, int n) {
    _hd.add(d);
    _hn.add(n);
    var i = _hd.length - 1;
    while (i > 0) {
      final p = (i - 1) >> 1;
      if (_hd[p] <= d) break;
      _hd[i] = _hd[p];
      _hn[i] = _hn[p];
      i = p;
    }
    _hd[i] = d;
    _hn[i] = n;
  }

  void _pop() {
    final lastD = _hd.removeLast(), lastN = _hn.removeLast();
    if (_hd.isEmpty) return;
    var i = 0;
    final len = _hd.length;
    while (true) {
      final l = 2 * i + 1;
      if (l >= len) break;
      final r = l + 1;
      final c = r < len && _hd[r] < _hd[l] ? r : l;
      if (_hd[c] >= lastD) break;
      _hd[i] = _hd[c];
      _hn[i] = _hn[c];
      i = c;
    }
    _hd[i] = lastD;
    _hn[i] = lastN;
  }
}

double _metersBetween(double lat1, double lng1, double lat2, double lng2) {
  const k = 111320.0;
  final dy = (lat2 - lat1) * k;
  final dx = (lng2 - lng1) * k * math.cos((lat1 + lat2) * math.pi / 360);
  return math.sqrt(dx * dx + dy * dy);
}

class _W {
  final _b = BytesBuilder(copy: false);
  void u32(int v) =>
      _b.add([v >>> 24 & 255, v >>> 16 & 255, v >>> 8 & 255, v & 255]);
  void uv(int v) {
    assert(v >= 0);
    while (v >= 0x80) {
      _b.addByte((v & 0x7f) | 0x80);
      v >>>= 7;
    }
    _b.addByte(v);
  }

  void sv(int v) => uv(v >= 0 ? v * 2 : -v * 2 - 1);
  Uint8List bytes() => _b.toBytes();
}

class _R {
  final Uint8List _d;
  int _i = 0;
  _R(this._d);
  int u32() {
    final v =
        (_d[_i] << 24) | (_d[_i + 1] << 16) | (_d[_i + 2] << 8) | _d[_i + 3];
    _i += 4;
    return v;
  }

  int uv() {
    var v = 0, shift = 0;
    while (true) {
      final b = _d[_i++];
      v |= (b & 0x7f) << shift;
      if (b < 0x80) return v;
      shift += 7;
    }
  }

  int sv() {
    final v = uv();
    return v.isEven ? v ~/ 2 : -(v + 1) ~/ 2;
  }
}
