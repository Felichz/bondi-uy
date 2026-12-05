import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:bondi_uy/logic/transit/raptor.dart';
import 'package:bondi_uy/logic/transit/streets.dart';
import 'package:bondi_uy/logic/transit/timetable.dart';

/// Compares the on-device planner against OTP: same origins, destinations and
/// departure times, earliest arrival of each.
///
///   dart run tool/compare_otp.dart --pack build/timetable/weekday.bin \
///     [--otp http://localhost:8099] [--n 2000] [--date 2026-12-07] [--csv out.csv]
///     [--streets streets.bin] [--reuse previous.csv] [--detour 1.2,1.3]
///     [--queries previous.csv] [--otp-debug] [--options]
///
/// --options also times routeOptions over the same queries, and checks that
/// its earliest option arrives when route() does.
///
/// --reuse takes the queries and OTP's answers from a previous --csv, so
/// changes to our planner can be measured without asking OTP again.
///
/// OTP must have been built from the same GTFS, and the date must be a day
/// the pack's service runs (a weekday for weekday.bin).
Future<void> main(List<String> args) async {
  String? arg(String name) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final pack = arg('--pack');
  if (pack == null) {
    stderr.writeln('usage: compare_otp.dart --pack weekday.bin [--otp url] [--n 2000]');
    exitCode = 64;
    return;
  }
  final otp = arg('--otp') ?? 'http://localhost:8099';
  final n = int.parse(arg('--n') ?? '2000');
  final date = arg('--date') ?? '2026-12-07';
  final csv = arg('--csv');
  final endpoint = Uri.parse('$otp/otp/routers/default/index/graphql');
  final midnight = DateTime.parse('${date}T03:00:00Z').millisecondsSinceEpoch ~/ 1000; // UTC-3

  final tt = Timetable.decode(File(pack).readAsBytesSync());
  final streetsFile = arg('--streets');
  final streets = streetsFile == null ? null : StreetGraph.decode(File(streetsFile).readAsBytesSync());
  final rnd = math.Random(7);
  final http = HttpClient()..maxConnectionsPerHost = 4;

  Future<Map<String, dynamic>?> ask(String query) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final req = await http.postUrl(endpoint);
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode({'query': query})));
        final res = await req.close().timeout(const Duration(seconds: 60));
        final body = await res.transform(utf8.decoder).join();
        if (res.statusCode != 200) continue;
        return jsonDecode(body) as Map<String, dynamic>;
      } catch (_) {}
    }
    return null;
  }

  (double, double) around(int stop, double radius) {
    final a = rnd.nextDouble() * 2 * math.pi, r = radius * math.sqrt(rnd.nextDouble());
    return (
      tt.lat[stop] + r * math.sin(a) / 111320,
      tt.lng[stop] + r * math.cos(a) / (111320 * math.cos(tt.lat[stop] * math.pi / 180)),
    );
  }

  String two(int v) => v.toString().padLeft(2, '0');
  String clock(int s) => '${two(s ~/ 3600)}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';

  // 1. Queries (and OTP's answers: fresh, or from a previous run's CSV).
  final queries = <(double, double, double, double, int)>[];
  final theirs = <int?>[], theirBuses = <int>[], otpFailed = <bool>[];
  final reuse = arg('--reuse');
  if (reuse != null) {
    for (final l in File(reuse).readAsLinesSync().skip(1).where((l) => l.isNotEmpty)) {
      final f = l.split(',');
      queries.add((double.parse(f[1]), double.parse(f[2]), double.parse(f[3]), double.parse(f[4]), int.parse(f[5])));
      theirs.add(f[8].isEmpty ? null : int.parse(f[8]));
      theirBuses.add(f[9].isEmpty ? 0 : int.parse(f[9]));
      otpFailed.add(f[10] == 'true');
    }
  } else {
    // The same queries as a previous run, asking OTP again (--queries), or new.
    final same = arg('--queries');
    if (same != null) {
      for (final l in File(same).readAsLinesSync().skip(1).where((l) => l.isNotEmpty)) {
        final f = l.split(',');
        queries.add((double.parse(f[1]), double.parse(f[2]), double.parse(f[3]), double.parse(f[4]), int.parse(f[5])));
      }
    }
    while (queries.length < n) {
      final a = rnd.nextInt(tt.stopCount), b = rnd.nextInt(tt.stopCount);
      final (la, lo) = around(a, 300);
      final (lb, lq) = around(b, 300);
      final d = meters(la, lo, lb, lq);
      if (d < 1000 || d > 14000) continue;
      queries.add((la, lo, lb, lq, 6 * 3600 + rnd.nextInt(16 * 3600)));
    }
    final n2 = queries.length;
    theirs.addAll(List.filled(n2, null));
    theirBuses.addAll(List.filled(n2, 0));
    otpFailed.addAll(List.filled(n2, false));
    // OTP removes some itineraries before answering (too much walking or
    // cost compared with others), sometimes the earliest one. --otp-debug
    // asks it to keep them, so the comparison is against everything it found.
    final debug = args.contains('--otp-debug') ? ',debugItineraryFilter:true' : '';
    var next = 0, done = 0;
    Future<void> worker() async {
      while (true) {
        final i = next++;
        if (i >= n2) return;
        final (la, lo, lb, lq, t) = queries[i];
        final r = await ask(
          '{plan(from:{lat:$la,lon:$lo},to:{lat:$lb,lon:$lq},date:"$date",time:"${clock(t)}",'
          'numItineraries:5,transportModes:[{mode:WALK},{mode:TRANSIT}]$debug)'
          '{itineraries{endTime legs{mode}}}}',
        );
        otpFailed[i] = r == null;
        for (final it in (r?['data']?['plan']?['itineraries'] as List?) ?? const []) {
          final end = ((it['endTime'] as num) ~/ 1000) - midnight;
          if (theirs[i] == null || end < theirs[i]!) {
            theirs[i] = end;
            theirBuses[i] = (it['legs'] as List).where((l) => l['mode'] == 'BUS').length;
          }
        }
        if (++done % 200 == 0) stdout.writeln('  OTP $done / $n2');
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
  }
  http.close();
  final total = queries.length;

  // 2. Walking detour: OTP's street distance over the straight line.
  var detours = <double>[];
  final sweep = arg('--detour');
  if (sweep != null) {
    detours = [for (final d in sweep.split(',')) double.parse(d)];
  } else {
    final http2 = HttpClient();
    final ratios = <double>[];
    for (var i = 0; i < 120; i++) {
      final a = rnd.nextInt(tt.stopCount);
      final (la, lo) = around(a, 100);
      final (lb, lq) = around(a, 1000);
      final d = meters(la, lo, lb, lq);
      if (d < 300) continue;
      final req = await http2.postUrl(endpoint);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode({
        'query': '{plan(from:{lat:$la,lon:$lo},to:{lat:$lb,lon:$lq},date:"$date",time:"12:00:00",'
            'transportModes:[{mode:WALK}]){itineraries{legs{distance}}}}',
      })));
      final r = jsonDecode(await (await req.close()).transform(utf8.decoder).join());
      final its = (r['data']?['plan']?['itineraries'] as List?) ?? const [];
      if (its.isEmpty) continue;
      ratios.add((its.first['legs'] as List).fold<double>(0, (s, l) => s + (l['distance'] as num)) / d);
    }
    http2.close();
    ratios.sort();
    detours = [ratios[ratios.length ~/ 2]];
    stdout.writeln(
      'Street distance over straight line: median ${detours.first.toStringAsFixed(3)} '
      '(p10 ${ratios[ratios.length ~/ 10].toStringAsFixed(2)}, p90 ${ratios[ratios.length * 9 ~/ 10].toStringAsFixed(2)}, ${ratios.length} samples)',
    );
  }

  for (final detour in detours) {
    final sw = Stopwatch()..start();
    final router = Router(
      tt,
      RouterConfig(
        detour: detour,
        link: double.parse(arg('--link') ?? '0'),
        maxAccess: double.parse(arg('--access') ?? '2700'),
      ),
      streets,
    );
    stdout.writeln('\n=== ${streets != null ? 'streets' : 'straight line'}, detour ${detour.toStringAsFixed(3)}: router built in ${sw.elapsedMilliseconds} ms (${router.footpaths} footpaths)');
    final results = <List<Object?>>[];
    sw
      ..reset()
      ..start();
    for (var i = 0; i < total; i++) {
      final (la, lo, lb, lq, t) = queries[i];
      final mine = router.route(fromLat: la, fromLng: lo, toLat: lb, toLng: lq, depart: t);
      results.add([i, la, lo, lb, lq, t, mine?.arrival, mine?.buses, theirs[i], theirBuses[i], otpFailed[i]]);
    }
    final oursMs = sw.elapsedMicroseconds;
    if (detours.length == 1 && csv != null) {
      File(csv).writeAsStringSync(
        'i,fromLat,fromLon,toLat,toLon,depart,ours,oursBuses,otp,otpBuses,otpError\n'
        '${results.map((r) => r.map((v) => v ?? '').join(',')).join('\n')}\n',
      );
    }
    _report(results, total, oursMs);
    if (args.contains('--options')) {
      final swo = Stopwatch()..start();
      var count = 0, differ = 0;
      for (var i = 0; i < total; i++) {
        final (la, lo, lb, lq, t) = queries[i];
        final options = router.routeOptions(fromLat: la, fromLng: lo, toLat: lb, toLng: lq, depart: t);
        count += options.length;
        final earliest = options.isEmpty ? null : options.map((o) => o.arrival).reduce(math.min);
        if (earliest != results[i][6]) differ++;
      }
      stdout.writeln(
        'routeOptions: ${(swo.elapsedMicroseconds / total / 1000).toStringAsFixed(2)} ms per query, '
        '${(count / total).toStringAsFixed(2)} options per query, earliest differs from route() in $differ',
      );
    }
  }
}

void _report(List<List<Object?>> results, int n, int oursMs) {
  final deltas = <int>[];
  var both = 0, onlyOurs = 0, onlyOtp = 0, neither = 0, otpErrors = 0;
  final byBuses = <int, List<int>>{};
  for (final r in results) {
    final mine = r[6] as int?, theirs = r[8] as int?;
    if (r[10] == true) {
      otpErrors++;
      continue;
    }
    if (mine != null && theirs != null) {
      both++;
      final d = mine - theirs;
      deltas.add(d);
      byBuses.putIfAbsent(math.min(r[9] as int, 3), () => []).add(d);
    } else if (mine != null) {
      onlyOurs++;
    } else if (theirs != null) {
      onlyOtp++;
    } else {
      neither++;
    }
  }
  String pct(List<int> l, bool Function(int) f) =>
      l.isEmpty ? '-' : '${(100 * l.where(f).length / l.length).toStringAsFixed(1)}%';
  int q(List<int> sorted, double p) => sorted[((sorted.length - 1) * p).round()];

  stdout.writeln('\n$n queries: both $both, only ours $onlyOurs, only OTP $onlyOtp, '
      'neither $neither, OTP errors $otpErrors');
  stdout.writeln('Our time per query: ${(oursMs / n / 1000).toStringAsFixed(2)} ms (VM, desktop)');
  void report(String label, List<int> d) {
    if (d.isEmpty) return;
    final s = [...d]..sort();
    stdout.writeln(
      '$label n=${d.length}: arrival (ours - OTP), s: median ${q(s, .5)}, p10 ${q(s, .1)}, p90 ${q(s, .9)}, '
      'p99 ${q(s, .99)}; within ±60 s ${pct(d, (x) => x.abs() <= 60)}, ±120 ${pct(d, (x) => x.abs() <= 120)}, '
      '±300 ${pct(d, (x) => x.abs() <= 300)}; we are later by >5 min ${pct(d, (x) => x > 300)}, '
      'earlier by >5 min ${pct(d, (x) => x < -300)}',
    );
  }

  report('all', deltas);
  for (final k in byBuses.keys.toList()..sort()) {
    report(k == 3 ? 'OTP best uses 3+ buses' : 'OTP best uses $k buses', byBuses[k]!);
  }

}
