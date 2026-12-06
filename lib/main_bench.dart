import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide Router, RouterConfig;

import 'logic/transit/raptor.dart';
import 'logic/transit/streets.dart';
import 'logic/transit/timetable.dart';

/// Measures the on-device planner on a phone or emulator: decoding the
/// packs, building the router, and 2000 queries.
///
///   python -m http.server 8765   (in a folder with weekday.bin.gz,
///                                 streets.bin.gz and queries.csv)
///   flutter run --profile -t lib/main_bench.dart \
///     --dart-define=BENCH_URL=http://10.0.2.2:8765
///
/// queries.csv has one query per row and an "ours" column with the desktop
/// result (the one used on 5/12/2026 came from the OTP comparison tool,
/// removed with OTP; see docs/planner.md), so the run also checks that the phone gives the same
/// arrivals. Results go to the log (and the screen).
void main() => runApp(const _Bench());

const _base = String.fromEnvironment(
  'BENCH_URL',
  defaultValue: 'http://10.0.2.2:8765',
);

class _Bench extends StatefulWidget {
  const _Bench();

  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> {
  final _lines = <String>[];

  void _log(String s) {
    // ignore: avoid_print
    print('BENCH $s');
    setState(() => _lines.add(s));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _run().catchError((Object e) => _log('error: $e')),
    );
  }

  Future<Uint8List> _get(String name) async {
    final http = HttpClient();
    try {
      final res = await (await http.getUrl(Uri.parse('$_base/$name'))).close();
      final b = BytesBuilder(copy: false);
      await for (final chunk in res) {
        b.add(chunk);
      }
      return b.takeBytes();
    } finally {
      http.close();
    }
  }

  Future<void> _run() async {
    _log('rss at start ${_mb(ProcessInfo.currentRss)}');
    final ttGz = await _get('weekday.bin.gz'),
        stGz = await _get('streets.bin.gz');
    final csv = String.fromCharCodes(await _get('queries.csv'));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final rss0 = ProcessInfo.currentRss;
    _log(
      'downloaded ${ttGz.length ~/ 1024} + ${stGz.length ~/ 1024} KB, rss ${_mb(rss0)}',
    );

    // The measuring runs in its own isolate, like the app builds its planner:
    // a long run on the UI thread makes Android close the app as unresponsive.
    final port = ReceivePort();
    port.listen((m) => _log(m as String));
    await Isolate.spawn(_measure, (ttGz, stGz, csv, port.sendPort));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final l in _lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(l),
              ),
          ],
        ),
      ),
    ),
  );
}

String _mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} MB';

Future<void> _measure((Uint8List, Uint8List, String, SendPort) input) async {
  final (ttGz, stGz, csv, out) = input;
  void log(String s) => out.send(s);
  final sw = Stopwatch()..start();
  final ttRaw = gzip.decode(ttGz), stRaw = gzip.decode(stGz);
  final gunzip = sw.elapsedMilliseconds;
  sw.reset();
  final tt = Timetable.decode(Uint8List.fromList(ttRaw));
  final decodeTt = sw.elapsedMilliseconds;
  sw.reset();
  final streets = StreetGraph.decode(Uint8List.fromList(stRaw));
  final decodeSt = sw.elapsedMilliseconds;
  sw.reset();
  final router = Router(tt, const RouterConfig(), streets);
  final build = sw.elapsedMilliseconds;
  log(
    'gunzip $gunzip ms, timetable $decodeTt ms, streets $decodeSt ms, router $build ms '
    '(${router.footpaths} footpaths), rss ${_mb(ProcessInfo.currentRss)}',
  );
  await Future<void>.delayed(Duration.zero);

  final rows =
      csv
          .split('\n')
          .skip(1)
          .where((l) => l.isNotEmpty)
          .map((l) => l.split(','))
          .toList();
  final times = <int>[];
  var same = 0, differ = 0;
  for (var pass = 0; pass < 2; pass++) {
    times.clear();
    same = differ = 0;
    for (final f in rows) {
      sw.reset();
      final j = router.route(
        fromLat: double.parse(f[1]),
        fromLng: double.parse(f[2]),
        toLat: double.parse(f[3]),
        toLng: double.parse(f[4]),
        depart: int.parse(f[5]),
      );
      times.add(sw.elapsedMicroseconds);
      if ((j?.arrival.toString() ?? '') == f[6]) {
        same++;
      } else {
        differ++;
      }
    }
    times.sort();
    int q(double p) => times[((times.length - 1) * p).round()];
    final total = times.fold<int>(0, (a, b) => a + b);
    log(
      '${pass == 0 ? 'first' : 'second'} pass, ${rows.length} queries: '
      'mean ${(total / times.length / 1000).toStringAsFixed(1)} ms, '
      'p50 ${(q(.5) / 1000).toStringAsFixed(1)}, p90 ${(q(.9) / 1000).toStringAsFixed(1)}, '
      'p99 ${(q(.99) / 1000).toStringAsFixed(1)}, max ${(times.last / 1000).toStringAsFixed(1)} ms; '
      'same arrival as desktop $same, different $differ',
    );
    await Future<void>.delayed(Duration.zero);
  }

  // What the app asks for: several options, with the walks' geometry.
  final optionTimes = <int>[];
  var options = 0;
  for (final f in rows.take(500)) {
    sw.reset();
    options +=
        router
            .routeOptions(
              fromLat: double.parse(f[1]),
              fromLng: double.parse(f[2]),
              toLat: double.parse(f[3]),
              toLng: double.parse(f[4]),
              depart: int.parse(f[5]),
            )
            .length;
    optionTimes.add(sw.elapsedMicroseconds);
  }
  optionTimes.sort();
  int qo(double p) => optionTimes[((optionTimes.length - 1) * p).round()];
  log(
    'routeOptions, ${optionTimes.length} queries (${(options / optionTimes.length).toStringAsFixed(1)} options each): '
    'p50 ${(qo(.5) / 1000).toStringAsFixed(1)}, p90 ${(qo(.9) / 1000).toStringAsFixed(1)}, '
    'p99 ${(qo(.99) / 1000).toStringAsFixed(1)}, max ${(optionTimes.last / 1000).toStringAsFixed(1)} ms',
  );
  log(
    'rss after queries ${_mb(ProcessInfo.currentRss)} (max ${_mb(ProcessInfo.maxRss)})',
  );
  log('done');
}
