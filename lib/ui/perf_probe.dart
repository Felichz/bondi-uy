// Frame meter for profiling on a phone: with --dart-define=PERF=true it
// prints, every 2 s, how many frames were drawn and how long build (UI
// thread) and raster (GPU thread) took. Off, it costs nothing.

import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

const perfProbe = bool.fromEnvironment('PERF');

/// What the app is doing, set by whoever knows (the phase), for the log.
String perfLabel = '';

void startPerfProbe() {
  if (!perfProbe) return;
  final build = <double>[], raster = <double>[], total = <double>[];
  var window = DateTime.now();
  // Gaps between frames shown while animating (one after another, less
  // than 200 ms apart): over 25 ms a frame was lost at 60 fps, over 50 ms
  // the stutter can be seen.
  var lastShown = 0, gap25 = 0, gap50 = 0, worstGap = 0.0;
  SchedulerBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      build.add(t.buildDuration.inMicroseconds / 1000);
      raster.add(t.rasterDuration.inMicroseconds / 1000);
      total.add(t.totalSpan.inMicroseconds / 1000);
      final shown = t.timestampInMicroseconds(FramePhase.rasterFinish);
      final gap = (shown - lastShown) / 1000;
      if (lastShown > 0 && gap < 200) {
        if (gap > 25) gap25++;
        if (gap > 50) gap50++;
        if (gap > worstGap) worstGap = gap;
      }
      lastShown = shown;
    }
    final now = DateTime.now();
    final s = now.difference(window).inMilliseconds / 1000;
    if (s < 2) return;
    String stats(List<double> v) {
      if (v.isEmpty) return '-';
      v.sort();
      double p(double q) => v[((v.length - 1) * q).round()];
      return '${p(.5).toStringAsFixed(1)}/${p(.9).toStringAsFixed(1)}/'
          '${v.last.toStringAsFixed(1)}';
    }

    // Over 16.6 ms of work on either thread: a frame lost at 60 fps.
    var slow = 0;
    for (var i = 0; i < build.length; i++) {
      if (build[i] > 16.6 || raster[i] > 16.6) slow++;
    }
    debugPrint(
      'PERF ${perfLabel.padRight(10)} fps ${(build.length / s).toStringAsFixed(0)}'
      ' slow $slow/${build.length}'
      ' build ${stats(build)} raster ${stats(raster)} (p50/p90/max ms)'
      ' gaps>25 $gap25 >50 $gap50 worst ${worstGap.toStringAsFixed(0)}',
    );
    gap25 = gap50 = 0;
    worstGap = 0;
    build.clear();
    raster.clear();
    total.clear();
    window = now;
  });
}
