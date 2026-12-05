// The walkable streets of the area, small enough to ship to a phone: only
// intersections (and a node every ~150 m along long streets), with the real
// length of each piece of street between them.
//
// A point (the user, a stop) is attached to the nearest piece of street, the
// way OTP links stops; walking distances come from a Dijkstra search over
// the graph.

import 'dart:math' as math;
import 'dart:typed_data';

class StreetGraph {
  /// Node coordinates in degrees.
  final Float64List lat, lng;

  /// Undirected edges: ends and length in meters.
  final Int32List eu, ev;
  final Float32List elen;

  // Adjacency (CSR, both directions): node → [edge].
  late final Int32List _start, _edge;

  // Grid of edges for snapping.
  static const _cell = 0.002; // degrees, ~200 m
  final _grid = <int, List<int>>{};

  StreetGraph(this.lat, this.lng, this.eu, this.ev, this.elen) {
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
      final la0 = _k(math.min(lat[a], lat[b])), la1 = _k(math.max(lat[a], lat[b]));
      final lo0 = _k(math.min(lng[a], lng[b])), lo1 = _k(math.max(lng[a], lng[b]));
      for (var x = la0; x <= la1; x++) {
        for (var y = lo0; y <= lo1; y++) {
          _grid.putIfAbsent(x * 100003 + y, () => []).add(e);
        }
      }
    }
  }

  int get nodeCount => lat.length;
  int get edgeCount => eu.length;

  static int _k(double deg) => (deg / _cell).floor();

  /// The nearest piece of street within [maxOffset] meters, or null. The
  /// straight link to it counts [scale] times its length.
  Snap? snap(double plat, double plng, {double maxOffset = 400, double scale = 1}) {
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
    return best == null || scale == 1 ? best : Snap(best.edge, best.pos, best.offset * scale);
  }

  /// A reusable Dijkstra workspace (not thread safe; one per isolate).
  Walker walker() => Walker._(this);

  // --- wire format -------------------------------------------------------

  static const _magic = 0x53545232; // "STR2"

  /// Nodes as coordinate deltas (1e-5 degrees, about a meter), then for each
  /// node its edges to higher-numbered nodes: (target delta, meters).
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
      final a = math.min(eu[e], ev[e]);
      out[a].add(e);
    }
    for (var a = 0; a < n; a++) {
      w.uv(out[a].length);
      for (final e in out[a]) {
        final b = eu[e] == a ? ev[e] : eu[e];
        w.uv(b - a);
        w.uv(elen[e].round());
      }
    }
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
    final eu = <int>[], ev = <int>[], len = <double>[];
    for (var a = 0; a < n; a++) {
      for (var c = r.uv(); c > 0; c--) {
        eu.add(a);
        ev.add(a + r.uv());
        len.add(r.uv().toDouble());
      }
    }
    return StreetGraph(
      lat,
      lng,
      Int32List.fromList(eu),
      Int32List.fromList(ev),
      Float32List.fromList(len),
    );
  }
}

/// A point attached to a street: edge, meters from the edge's first end, and
/// the straight distance from the point to the street.
class Snap {
  final int edge;
  final double pos, offset;
  const Snap(this.edge, this.pos, this.offset);
}

class Walker {
  final StreetGraph g;
  final Float64List _dist;
  final _touched = <int>[];
  Snap? _from;
  double _limit = 0;

  // Binary heap of (distance, node), with lazy deletion.
  final _hd = <double>[];
  final _hn = <int>[];

  Walker._(this.g) : _dist = Float64List(g.nodeCount)..fillRange(0, g.nodeCount, double.infinity);

  /// Walking distances from [from] to every node within [limit] meters.
  void run(Snap from, double limit) {
    for (final i in _touched) {
      _dist[i] = double.infinity;
    }
    _touched.clear();
    _hd.clear();
    _hn.clear();
    _from = from;
    _limit = limit;
    final e = from.edge;
    _relax(g.eu[e], from.offset + from.pos);
    _relax(g.ev[e], from.offset + g.elen[e] - from.pos);
    while (_hn.isNotEmpty) {
      final d = _hd[0], u = _hn[0];
      _pop();
      if (d > _dist[u] || d > limit) continue;
      for (var k = g._start[u]; k < g._start[u + 1]; k++) {
        final ed = g._edge[k];
        final v = g.eu[ed] == u ? g.ev[ed] : g.eu[ed];
        final nd = d + g.elen[ed];
        if (nd <= limit) _relax(v, nd);
      }
    }
  }

  /// Walking meters from the last [run]'s origin to [to] (infinity if it is
  /// beyond the limit).
  double to(Snap to) {
    final e = to.edge;
    var d = math.min(_dist[g.eu[e]] + to.pos, _dist[g.ev[e]] + g.elen[e] - to.pos);
    final f = _from!;
    if (f.edge == e) d = math.min(d, f.offset + (f.pos - to.pos).abs());
    d += to.offset;
    return d <= _limit ? d : double.infinity;
  }

  void _relax(int v, double d) {
    if (d >= _dist[v]) return;
    if (_dist[v] == double.infinity) _touched.add(v);
    _dist[v] = d;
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

class _W {
  final _b = BytesBuilder(copy: false);
  void u32(int v) => _b.add([v >>> 24 & 255, v >>> 16 & 255, v >>> 8 & 255, v & 255]);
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
    final v = (_d[_i] << 24) | (_d[_i + 1] << 16) | (_d[_i + 2] << 8) | _d[_i + 3];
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
