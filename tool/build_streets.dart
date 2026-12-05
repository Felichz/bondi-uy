import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:bondi_uy/logic/transit/streets.dart';

/// Builds the walking street graph from an OSM extract (.osm.pbf), already
/// cropped to the area (backend/otp/build-graph.sh does the crop).
///
///   dart run tool/build_streets.dart --osm montevideo.osm.pbf --out build/streets.bin
///
/// Keeps the streets a pedestrian can use, with OTP 2.7's default tag mapping
/// (OsmTagMapper, OsmEntity: trunk and motorways are for cars; access=no
/// closes a way unless foot allows it; access=private does not close it),
/// only the largest connected piece, and only intersections plus the points
/// needed to follow curves within 4 m.
Future<void> main(List<String> args) async {
  String? arg(String name) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final osm = arg('--osm'), out = arg('--out') ?? 'build/streets.bin';
  if (osm == null) {
    stderr.writeln('usage: build_streets.dart --osm <file.osm.pbf> [--out <file>]');
    exitCode = 64;
    return;
  }
  final sw = Stopwatch()..start();
  final data = File(osm).readAsBytesSync();

  // Pass 1: walkable ways, and how many ways use each node.
  final ways = <Int64List>[];
  final steps = <bool>[];
  final uses = <int, int>{};
  for (final block in _blocks(data)) {
    block.ways((tags, refs) {
      if (!_walkable(tags) || refs.length < 2) return;
      ways.add(refs);
      steps.add(tags['highway'] == 'steps');
      for (var i = 0; i < refs.length; i++) {
        final end = i == 0 || i == refs.length - 1;
        uses[refs[i]] = (uses[refs[i]] ?? 0) + (end ? 2 : 1);
      }
    });
  }

  // Pass 2: coordinates of those nodes.
  final coord = <int, (double, double)>{};
  final signals = <int>{};
  for (final block in _blocks(data)) {
    block.nodes((id, lat, lng, signal) {
      if (!uses.containsKey(id)) return;
      coord[id] = (lat, lng);
      if (signal) signals.add(id);
    });
  }
  stdout.writeln('${ways.length} walkable ways, ${uses.length} nodes (${sw.elapsedMilliseconds} ms)');

  // Graph: intersections, ends, and a node every ~150 m.
  final index = <int, int>{};
  final nlat = <double>[], nlng = <double>[];
  final nflag = <int>[]; // 1: a real intersection (OTP's vertex), 2: signals
  int node(int id) => index.putIfAbsent(id, () {
    final (la, lo) = coord[id]!;
    nlat.add(la);
    nlng.add(lo);
    nflag.add((uses[id]! > 1 ? 1 : 0) | (signals.contains(id) ? 2 : 0));
    return nlat.length - 1;
  });
  final edges = <int, double>{}; // (a << 32 | b), a < b → meters
  final stepEdges = <int>{};
  void edge(int a, int b, double m, bool isSteps) {
    if (a == b) return;
    final key = a < b ? (a << 32) | b : (b << 32) | a;
    final old = edges[key];
    if (old == null || m < old) {
      edges[key] = m;
      if (isSteps) {
        stepEdges.add(key);
      } else {
        stepEdges.remove(key);
      }
    }
  }

  // Between two intersections a street is kept as straight pieces that stay
  // within 4 m of the real line (Douglas-Peucker), so points snap to the
  // street they are really next to, even on curves.
  for (var w = 0; w < ways.length; w++) {
    final refs = ways[w];
    if (!refs.every(coord.containsKey)) continue; // crossing the crop's edge
    var start = 0;
    for (var i = 1; i < refs.length; i++) {
      if (uses[refs[i]]! > 1 || i == refs.length - 1) {
        final chain = refs.sublist(start, i + 1);
        final keep = _simplify([for (final r in chain) coord[r]!], 4);
        for (var k = 1; k < keep.length; k++) {
          var m = 0.0;
          for (var j = keep[k - 1] + 1; j <= keep[k]; j++) {
            final (a1, o1) = coord[chain[j - 1]]!;
            final (a2, o2) = coord[chain[j]]!;
            m += _meters(a1, o1, a2, o2);
          }
          edge(node(chain[keep[k - 1]]), node(chain[keep[k]]), m, steps[w]);
        }
        start = i;
      }
    }
  }

  // Largest connected piece only (a stop snapped to an island is useless).
  final n = nlat.length;
  final parent = Int32List.fromList(List.generate(n, (i) => i));
  int find(int x) {
    while (parent[x] != x) {
      parent[x] = parent[parent[x]];
      x = parent[x];
    }
    return x;
  }

  for (final k in edges.keys) {
    final a = find(k >> 32), b = find(k & 0xffffffff);
    if (a != b) parent[a] = b;
  }
  final size = <int, int>{};
  for (var i = 0; i < n; i++) {
    size[find(i)] = (size[find(i)] ?? 0) + 1;
  }
  final main = size.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

  // Renumber the kept nodes along a Z-order curve: neighbours get close
  // numbers, so the deltas on the wire stay small.
  final kept = [for (var i = 0; i < n; i++) if (find(i) == main) i];
  final minLat = kept.map((i) => nlat[i]).reduce(math.min);
  final minLng = kept.map((i) => nlng[i]).reduce(math.min);
  int z(int i) {
    final x = ((nlng[i] - minLng) * 1e4).round(), y = ((nlat[i] - minLat) * 1e4).round();
    var r = 0;
    for (var b = 0; b < 16; b++) {
      r |= ((x >> b) & 1) << (2 * b) | ((y >> b) & 1) << (2 * b + 1);
    }
    return r;
  }

  kept.sort((a, b) => z(a).compareTo(z(b)));
  final renum = Int32List(n)..fillRange(0, n, -1);
  for (var i = 0; i < kept.length; i++) {
    renum[kept[i]] = i;
  }
  final eu = <int>[], ev = <int>[], len = <double>[], ef = <int>[];
  for (final MapEntry(:key, :value) in edges.entries) {
    final a = renum[key >> 32], b = renum[key & 0xffffffff];
    if (a < 0 || b < 0) continue;
    eu.add(a);
    ev.add(b);
    len.add(value);
    ef.add(stepEdges.contains(key) ? StreetGraph.steps : 0);
  }
  final g = StreetGraph(
    Float64List.fromList([for (final i in kept) nlat[i]]),
    Float64List.fromList([for (final i in kept) nlng[i]]),
    Int32List.fromList(eu),
    Int32List.fromList(ev),
    Float32List.fromList(len),
    nodeFlags: Uint8List.fromList([for (final i in kept) nflag[i]]),
    edgeFlags: Uint8List.fromList(ef),
  );
  final bytes = g.encode();
  File(out).parent.createSync(recursive: true);
  File(out).writeAsBytesSync(bytes);
  final gz = gzip.encode(bytes);
  File('$out.gz').writeAsBytesSync(gz);
  stdout.writeln(
    '${g.nodeCount} nodes, ${g.edgeCount} edges (dropped ${n - kept.length} nodes off the main piece); '
    '${(bytes.length / 1024).round()} KB raw, ${(gz.length / 1024).round()} KB gzip (${sw.elapsedMilliseconds} ms)',
  );
}

// OTP 2.7, OsmEntity.NON_ROUTABLE_HIGHWAYS.
const _nonRoutable = {
  'proposed', 'planned', 'construction', 'razed', 'raceway', 'abandoned',
  'historic', 'no', 'emergency_bay', 'rest_area', 'services', 'bus_guideway',
  'escape',
};

// OTP 2.7, OsmTagMapper: cars only.
const _carOnly = {'trunk', 'trunk_link', 'motorway', 'motorway_link'};

bool _denied(String? v) => v == 'no' || v == 'license';
bool _allowed(String? v) =>
    v == 'yes' || v == '1' || v == 'true' || v == 'designated' ||
    v == 'official' || v == 'permissive' || v == 'unknown';

bool _walkable(Map<String, String> t) {
  final h = t['highway'];
  if (h != null && _nonRoutable.contains(h)) return false;
  final platform = (t['public_transport'] == 'platform' || t['railway'] == 'platform') &&
      t['usage'] != 'tourism';
  final indoor = t['indoor'] == 'corridor' || t['indoor'] == 'area';
  if (h == null && !platform && !indoor) return false;
  var walk = !(_carOnly.contains(h) || t['motorroad'] == 'yes');
  if (_denied(t['access'])) walk = false;
  if (_denied(t['foot'])) {
    walk = false;
  } else if (_allowed(t['foot'])) {
    walk = true;
  }
  if (t['cycleway'] == 'construction') walk = false;
  return walk;
}

/// Indexes of the points to keep so the line stays within [tol] meters.
List<int> _simplify(List<(double, double)> p, double tol) {
  final keep = List.filled(p.length, false);
  keep[0] = keep[p.length - 1] = true;
  final stack = [(0, p.length - 1)];
  while (stack.isNotEmpty) {
    final (a, b) = stack.removeLast();
    if (b - a < 2) continue;
    final kx = math.cos(p[a].$1 * math.pi / 180) * 111320;
    const ky = 111320.0;
    final ax = p[a].$2 * kx, ay = p[a].$1 * ky;
    final dx = p[b].$2 * kx - ax, dy = p[b].$1 * ky - ay;
    final l2 = dx * dx + dy * dy;
    var worst = -1.0, at = -1;
    for (var i = a + 1; i < b; i++) {
      final px = p[i].$2 * kx - ax, py = p[i].$1 * ky - ay;
      var t = l2 == 0 ? 0.0 : (px * dx + py * dy) / l2;
      t = t.clamp(0.0, 1.0);
      final ex = px - t * dx, ey = py - t * dy;
      final d = math.sqrt(ex * ex + ey * ey);
      if (d > worst) {
        worst = d;
        at = i;
      }
    }
    if (worst > tol) {
      keep[at] = true;
      stack
        ..add((a, at))
        ..add((at, b));
    }
  }
  return [for (var i = 0; i < p.length; i++) if (keep[i]) i];
}

double _meters(double lat1, double lng1, double lat2, double lng2) {
  const k = 111320.0;
  final dy = (lat2 - lat1) * k;
  final dx = (lng2 - lng1) * k * math.cos((lat1 + lat2) * math.pi / 360);
  return math.sqrt(dx * dx + dy * dy);
}

// --- a minimal OSM PBF reader (zlib blobs, dense nodes, ways) -------------

Iterable<_Block> _blocks(Uint8List f) sync* {
  var i = 0;
  while (i + 4 <= f.length) {
    final hl = (f[i] << 24) | (f[i + 1] << 16) | (f[i + 2] << 8) | f[i + 3];
    i += 4;
    final h = _Pb(f, i, i + hl);
    i += hl;
    String? type;
    var size = 0;
    while (h.more) {
      final (field, wt) = h.key();
      if (field == 1) {
        type = String.fromCharCodes(h.bytes());
      } else if (field == 3) {
        size = h.varint();
      } else {
        h.skip(wt);
      }
    }
    final blob = _Pb(f, i, i + size);
    i += size;
    if (type != 'OSMData') continue;
    Uint8List? raw;
    while (blob.more) {
      final (field, wt) = blob.key();
      if (field == 1) {
        raw = blob.bytes();
      } else if (field == 3) {
        raw = Uint8List.fromList(zlib.decode(blob.bytes()));
      } else if (field == 4 || field == 7) {
        throw const FormatException('only zlib-compressed PBF is supported');
      } else {
        blob.skip(wt);
      }
    }
    if (raw != null) yield _Block(raw);
  }
}

class _Block {
  final Uint8List d;
  final strings = <String>[];
  final groups = <(int, int)>[];
  int gran = 100, latOff = 0, lonOff = 0;

  _Block(this.d) {
    final p = _Pb(d, 0, d.length);
    while (p.more) {
      final (field, wt) = p.key();
      switch (field) {
        case 1:
          final st = p.sub();
          while (st.more) {
            final (f2, w2) = st.key();
            if (f2 == 1) {
              strings.add(utf8.decode(st.bytes(), allowMalformed: true));
            } else {
              st.skip(w2);
            }
          }
        case 2:
          final g = p.sub();
          groups.add((g.i, g.end));
        case 17:
          gran = p.varint();
        case 19:
          latOff = p.varint();
        case 20:
          lonOff = p.varint();
        default:
          p.skip(wt);
      }
    }
  }

  /// Nodes, and whether each has crossing=traffic_signals (OTP's walking
  /// traffic light).
  void nodes(void Function(int id, double lat, double lng, bool signal) f) {
    final crossing = strings.indexOf('crossing'), signals = strings.indexOf('traffic_signals');
    for (final (s, e) in groups) {
      final g = _Pb(d, s, e);
      while (g.more) {
        final (field, wt) = g.key();
        if (field != 2) {
          g.skip(wt);
          continue;
        }
        final dn = g.sub();
        List<int> ids = const [], lats = const [], lons = const [], kv = const [];
        while (dn.more) {
          final (f2, w2) = dn.key();
          if (f2 == 1) {
            ids = dn.packedSint();
          } else if (f2 == 8) {
            lats = dn.packedSint();
          } else if (f2 == 9) {
            lons = dn.packedSint();
          } else if (f2 == 10) {
            kv = dn.packed();
          } else {
            dn.skip(w2);
          }
        }
        var id = 0, la = 0, lo = 0, j = 0;
        for (var k = 0; k < ids.length; k++) {
          id += ids[k];
          la += lats[k];
          lo += lons[k];
          // keys_vals: (key, value)* 0 per node.
          var signal = false;
          while (j < kv.length && kv[j] != 0) {
            if (kv[j] == crossing && kv[j + 1] == signals) signal = true;
            j += 2;
          }
          j++;
          f(id, (latOff + gran * la) * 1e-9, (lonOff + gran * lo) * 1e-9, signal);
        }
      }
    }
  }

  void ways(void Function(Map<String, String> tags, Int64List refs) f) {
    for (final (s, e) in groups) {
      final g = _Pb(d, s, e);
      while (g.more) {
        final (field, wt) = g.key();
        if (field != 3) {
          g.skip(wt);
          continue;
        }
        final w = g.sub();
        List<int> keys = const [], vals = const [], refs = const [];
        while (w.more) {
          final (f2, w2) = w.key();
          if (f2 == 2) {
            keys = w.packed();
          } else if (f2 == 3) {
            vals = w.packed();
          } else if (f2 == 8) {
            refs = w.packedSint();
          } else {
            w.skip(w2);
          }
        }
        final tags = {for (var k = 0; k < keys.length; k++) strings[keys[k]]: strings[vals[k]]};
        final abs = Int64List(refs.length);
        var id = 0;
        for (var k = 0; k < refs.length; k++) {
          id += refs[k];
          abs[k] = id;
        }
        f(tags, abs);
      }
    }
  }
}

class _Pb {
  final Uint8List d;
  int i;
  final int end;
  _Pb(this.d, this.i, this.end);

  bool get more => i < end;

  int varint() {
    var v = 0, shift = 0;
    while (true) {
      final b = d[i++];
      v |= (b & 0x7f) << shift;
      if (b < 0x80) return v;
      shift += 7;
    }
  }

  (int, int) key() {
    final k = varint();
    return (k >> 3, k & 7);
  }

  Uint8List bytes() {
    final n = varint();
    final b = Uint8List.sublistView(d, i, i + n);
    i += n;
    return b;
  }

  _Pb sub() {
    final n = varint();
    final p = _Pb(d, i, i + n);
    i += n;
    return p;
  }

  List<int> packed() {
    final p = sub(), out = <int>[];
    while (p.more) {
      out.add(p.varint());
    }
    return out;
  }

  List<int> packedSint() {
    final p = sub(), out = <int>[];
    while (p.more) {
      final v = p.varint();
      out.add((v >>> 1) ^ -(v & 1));
    }
    return out;
  }

  void skip(int wt) {
    switch (wt) {
      case 0:
        varint();
      case 1:
        i += 8;
      case 2:
        final n = varint(); // (i += varint() would read i before varint moves it)
        i += n;
      case 5:
        i += 4;
      default:
        throw FormatException('wire type $wt');
    }
  }
}
