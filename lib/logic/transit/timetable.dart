// The timetable of one day type (weekday, Saturday or Sunday), small enough
// to ship to a phone and read without a server.
//
// Buses of a line that stop at the same stops in the same order form a
// *pattern*. A pattern holds its trips sorted by departure; the times of one
// trip are stored flat (arrival and departure per stop, in seconds from
// midnight; GTFS allows more than 24 h).
//
// On the wire, most trips of a pattern run the same way, only starting at
// another hour: the run times are kept once per *template*, and each trip is
// just (template, start). Integers are varints; positions are deltas.

import 'dart:convert';
import 'dart:typed_data';

class Pattern {
  /// Index into [Timetable.routes].
  final int route;

  /// Indexes into [Timetable.stopIds].
  final Int32List stops;

  /// `trips * stops.length` values, trip after trip. Trips are sorted by their
  /// departure from the first stop.
  final Int32List arr;
  final Int32List dep;

  /// GTFS shape of the pattern's trips (the most common one, without the feed
  /// prefix), and the headsign shown on the bus (the most common one). Empty
  /// when the feed does not say.
  final String shape, headsign;

  const Pattern(
    this.route,
    this.stops,
    this.arr,
    this.dep, {
    this.shape = '',
    this.headsign = '',
  });

  int get length => stops.length;
  int get trips => length == 0 ? 0 : dep.length ~/ length;
}

class Timetable {
  final List<String> stopIds;
  final List<String> stopNames;

  /// Stop coordinates in degrees.
  final Float64List lat, lng;

  /// Line names ("D11", "60"), one per route.
  final List<String> routes;
  final List<Pattern> patterns;

  Timetable({
    required this.stopIds,
    required this.stopNames,
    required this.lat,
    required this.lng,
    required this.routes,
    required this.patterns,
  });

  int get stopCount => stopIds.length;
  int get tripCount => patterns.fold(0, (a, p) => a + p.trips);

  static const _magic = 0x42555332; // "BUS2"

  Uint8List encode() {
    final w = _Writer();
    w.u32(_magic);

    w.uv(stopIds.length);
    var pla = 0, plo = 0;
    for (var i = 0; i < stopIds.length; i++) {
      w.str(stopIds[i]);
      w.str(stopNames[i]);
      final la = (lat[i] * 1e6).round(), lo = (lng[i] * 1e6).round();
      w.sv(la - pla);
      w.sv(lo - plo);
      pla = la;
      plo = lo;
    }

    w.uv(routes.length);
    for (final r in routes) {
      w.str(r);
    }

    // Templates: run times relative to the first departure, shared by trips.
    final templateOf = <String, int>{};
    final templates = <List<int>>[];
    final tripTemplate = <List<int>>[]; // per pattern: template of each trip
    for (final p in patterns) {
      final n = p.length;
      final ids = <int>[];
      for (var t = 0; t < p.trips; t++) {
        final base = p.dep[t * n];
        final v = <int>[];
        for (var i = 0; i < n; i++) {
          // Arrival after the previous departure; dwell after the arrival.
          final a = p.arr[t * n + i], d = p.dep[t * n + i];
          v.add(i == 0 ? 0 : a - p.dep[t * n + i - 1]);
          v.add(d - a);
        }
        assert(base >= 0);
        final key = v.join(',');
        ids.add(
          templateOf.putIfAbsent(key, () {
            templates.add(v);
            return templates.length - 1;
          }),
        );
      }
      tripTemplate.add(ids);
    }

    w.uv(templates.length);
    for (final t in templates) {
      w.uv(t.length ~/ 2);
      for (final x in t) {
        w.uv(x);
      }
    }

    w.uv(patterns.length);
    for (var k = 0; k < patterns.length; k++) {
      final p = patterns[k];
      final n = p.length;
      w.uv(p.route);
      w.uv(n);
      w.str(p.shape);
      w.str(p.headsign);
      var prev = 0;
      for (final s in p.stops) {
        w.sv(s - prev);
        prev = s;
      }
      w.uv(p.trips);
      var last = 0;
      for (var t = 0; t < p.trips; t++) {
        final start = p.dep[t * n];
        w.uv(tripTemplate[k][t]);
        w.uv(start - last);
        last = start;
      }
    }
    return w.bytes();
  }

  static Timetable decode(Uint8List data) {
    final r = _Reader(data);
    if (r.u32() != _magic) throw const FormatException('not a timetable');

    final ns = r.uv();
    final ids = <String>[], names = <String>[];
    final lat = Float64List(ns), lng = Float64List(ns);
    var la = 0, lo = 0;
    for (var i = 0; i < ns; i++) {
      ids.add(r.str());
      names.add(r.str());
      la += r.sv();
      lo += r.sv();
      lat[i] = la / 1e6;
      lng[i] = lo / 1e6;
    }

    final routes = [for (var i = r.uv(); i > 0; i--) r.str()];

    final templates = <Int32List>[];
    for (var c = r.uv(); c > 0; c--) {
      final n = r.uv();
      final v = Int32List(n * 2);
      for (var i = 0; i < v.length; i++) {
        v[i] = r.uv();
      }
      templates.add(v);
    }

    final patterns = <Pattern>[];
    for (var c = r.uv(); c > 0; c--) {
      final route = r.uv();
      final n = r.uv();
      final shape = r.str(), headsign = r.str();
      final stops = Int32List(n);
      var prev = 0;
      for (var i = 0; i < n; i++) {
        prev += r.sv();
        stops[i] = prev;
      }
      final trips = r.uv();
      final arr = Int32List(trips * n), dep = Int32List(trips * n);
      var start = 0;
      for (var t = 0; t < trips; t++) {
        final tpl = templates[r.uv()];
        start += r.uv();
        var clock = start;
        for (var i = 0; i < n; i++) {
          final a = i == 0 ? start : clock + tpl[i * 2];
          final d = a + tpl[i * 2 + 1];
          arr[t * n + i] = a;
          dep[t * n + i] = d;
          clock = d;
        }
      }
      patterns.add(
        Pattern(route, stops, arr, dep, shape: shape, headsign: headsign),
      );
    }
    return Timetable(
      stopIds: ids,
      stopNames: names,
      lat: lat,
      lng: lng,
      routes: routes,
      patterns: patterns,
    );
  }
}

class _Writer {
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

  /// Zigzag, valid up to 2^62.
  void sv(int v) => uv(v >= 0 ? v * 2 : -v * 2 - 1);

  void str(String s) {
    final b = utf8.encode(s);
    uv(b.length);
    _b.add(b);
  }

  Uint8List bytes() => _b.toBytes();
}

class _Reader {
  final Uint8List _d;
  int _i = 0;
  _Reader(this._d);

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

  String str() {
    final n = uv();
    final s = utf8.decode(_d.sublist(_i, _i + n));
    _i += n;
    return s;
  }
}
