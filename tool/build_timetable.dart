import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bondi_uy/logic/transit/timetable.dart';

/// Builds the timetable packs (one per day type) from an extracted GTFS.
///
///   dart run tool/build_timetable.dart --gtfs path/to/gtfs --out build/timetable
///
/// Writes weekday.bin, saturday.bin and sunday.bin (and .bin.gz). Each pattern
/// keeps the most common shape_id and trip_headsign of its trips.
Future<void> main(List<String> args) async {
  String? arg(String name) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final dir = arg('--gtfs'), out = arg('--out') ?? 'build/timetable';
  if (dir == null) {
    stderr.writeln('usage: build_timetable.dart --gtfs <dir> [--out <dir>]');
    exitCode = 64;
    return;
  }
  Directory(out).createSync(recursive: true);

  // Which service runs on which day type.
  final days = {'weekday': <String>{}, 'saturday': <String>{}, 'sunday': <String>{}};
  await for (final r in _rows('$dir/calendar.txt')) {
    final id = r['service_id']!;
    if (r['monday'] == '1') days['weekday']!.add(id);
    if (r['saturday'] == '1') days['saturday']!.add(id);
    if (r['sunday'] == '1') days['sunday']!.add(id);
  }

  final routeName = <String, String>{};
  await for (final r in _rows('$dir/routes.txt')) {
    routeName[r['route_id']!] = r['route_short_name']!;
  }
  final stopInfo = <String, (String, double, double)>{};
  await for (final r in _rows('$dir/stops.txt')) {
    stopInfo[r['stop_id']!] = (
      r['stop_name']!,
      double.parse(r['stop_lat']!),
      double.parse(r['stop_lon']!),
    );
  }
  // trip → (route, service, shape, headsign)
  final tripInfo = <String, (String, String, String, String)>{};
  await for (final r in _rows('$dir/trips.txt')) {
    tripInfo[r['trip_id']!] = (
      r['route_id']!,
      r['service_id']!,
      r['shape_id'] ?? '',
      r['trip_headsign'] ?? '',
    );
  }

  // stop_times once, grouped by trip.
  final byTrip = <String, List<(String, int, int)>>{};
  await for (final r in _rows('$dir/stop_times.txt')) {
    byTrip.putIfAbsent(r['trip_id']!, () => []).add((
      r['stop_id']!,
      _time(r['arrival_time']!),
      _time(r['departure_time']!),
    ));
  }
  // The file is ordered by stop_sequence inside each trip.

  for (final MapEntry(key: day, value: services) in days.entries) {
    final patterns = <String, _Draft>{};
    for (final MapEntry(key: trip, value: st) in byTrip.entries) {
      final info = tripInfo[trip];
      if (info == null || !services.contains(info.$2)) continue;
      final key = '${info.$1}|${st.map((e) => e.$1).join(',')}';
      patterns
          .putIfAbsent(key, () => _Draft(info.$1, [for (final e in st) e.$1]))
          .add(st, info.$3, info.$4);
    }

    final usedStops = <String, int>{};
    for (final p in patterns.values) {
      for (final s in p.stops) {
        usedStops.putIfAbsent(s, () => usedStops.length);
      }
    }
    final routeIndex = <String, int>{};
    final built = <Pattern>[];
    for (final p in patterns.values) {
      final n = p.stops.length;
      p.trips.sort((a, b) => a.first.$3.compareTo(b.first.$3));
      final arr = Int32List(n * p.trips.length), dep = Int32List(n * p.trips.length);
      for (var t = 0; t < p.trips.length; t++) {
        var clock = p.trips[t].first.$3;
        for (var i = 0; i < n; i++) {
          final (_, a0, d0) = p.trips[t][i];
          final a = i == 0 ? clock : (a0 < clock ? clock : a0);
          final d = d0 < a ? a : d0;
          arr[t * n + i] = a;
          dep[t * n + i] = d;
          clock = d;
        }
      }
      built.add(
        Pattern(
          routeIndex.putIfAbsent(p.route, () => routeIndex.length),
          Int32List.fromList([for (final s in p.stops) usedStops[s]!]),
          arr,
          dep,
          shape: _most(p.shapes),
          headsign: _most(p.headsigns),
        ),
      );
    }

    final ids = usedStops.keys.toList();
    final tt = Timetable(
      stopIds: ids,
      stopNames: [for (final s in ids) stopInfo[s]!.$1],
      lat: Float64List.fromList([for (final s in ids) stopInfo[s]!.$2]),
      lng: Float64List.fromList([for (final s in ids) stopInfo[s]!.$3]),
      routes: [for (final r in routeIndex.keys) routeName[r] ?? r],
      patterns: built,
    );
    final bytes = tt.encode();
    File('$out/$day.bin').writeAsBytesSync(bytes);
    final gz = gzip.encode(bytes);
    File('$out/$day.bin.gz').writeAsBytesSync(gz);
    stdout.writeln(
      '$day: ${tt.tripCount} trips, ${built.length} patterns, ${ids.length} stops, '
      '${(bytes.length / 1024).round()} KB raw, ${(gz.length / 1024).round()} KB gzip',
    );
  }
}

class _Draft {
  final String route;
  final List<String> stops;
  final trips = <List<(String, int, int)>>[];
  final shapes = <String, int>{}, headsigns = <String, int>{};
  _Draft(this.route, this.stops);

  void add(List<(String, int, int)> stopTimes, String shape, String headsign) {
    trips.add(stopTimes);
    shapes.update(shape, (c) => c + 1, ifAbsent: () => 1);
    headsigns.update(headsign, (c) => c + 1, ifAbsent: () => 1);
  }
}

/// The most common non-empty value (the first one among equals).
String _most(Map<String, int> counts) {
  var best = '', bestCount = 0;
  for (final MapEntry(key: value, value: count) in counts.entries) {
    if (value.isNotEmpty && count > bestCount) {
      best = value;
      bestCount = count;
    }
  }
  return best;
}

int _time(String s) {
  final p = s.trim().split(':');
  return int.parse(p[0]) * 3600 + int.parse(p[1]) * 60 + int.parse(p[2]);
}

/// Rows of a GTFS CSV as maps (handles quoted fields).
Stream<Map<String, String>> _rows(String path) async* {
  List<String>? header;
  await for (final line in File(path)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter())) {
    if (line.isEmpty) continue;
    final f = _split(header == null ? line.replaceFirst('﻿', '') : line);
    if (header == null) {
      header = f;
      continue;
    }
    yield {for (var i = 0; i < header.length && i < f.length; i++) header[i]: f[i]};
  }
}

List<String> _split(String line) {
  final out = <String>[];
  final b = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          b.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        b.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      out.add(b.toString());
      b.clear();
    } else {
      b.write(c);
    }
  }
  out.add(b.toString());
  return out;
}
