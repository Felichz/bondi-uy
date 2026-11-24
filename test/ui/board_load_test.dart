// The board's cost is bounded: it must not grow with how fast the app talks
// (the demo runs the trip at ×30 and ×60, so the logic makes dozens of calls
// a second).

import 'package:bondi_uy/contract/traces.dart';
import 'package:bondi_uy/ui/web/under_the_hood.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('the board costs the same however fast the app talks', (
    tester,
  ) async {
    final a = await Harness.mount(
      tester,
      prefix: 'board_load',
      demo: true,
      frame: true,
      size: const Size(1536, 745),
    );
    await a.wait(const Duration(seconds: 2));
    final traces = a.traces!;
    var n = 0;

    /// Two seconds of frames, with [perFrame] rounds of calls in each one.
    Future<Map<String, int>> run(int perFrame) async {
      // Let what the previous run left fade out.
      await a.wait(const Duration(seconds: 2));
      BoardLoad.reset();
      for (var f = 0; f < 120; f++) {
        for (var k = 0; k < perFrame; k++) {
          n++;
          traces.emit(
            Piece.location,
            Piece.controller,
            'location(-34.90$n, -56.12$n)',
            result: '$n m/s',
          );
          traces.emit(Piece.controller, Piece.navigator, 'process(sample)');
          traces.emit(Piece.controller, Piece.arrivals, 'arrivals("$n")');
          traces.emit(
            Piece.arrivals,
            Piece.controller,
            'arrivals("$n")',
            result: '$n buses',
          );
          traces.emit(Piece.interfaceValue, Piece.controller, 'writeQuery($n)');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      return {
        'console updates': BoardLoad.consoleUpdates,
        'pulses': BoardLoad.pulses,
        'pulses at once': BoardLoad.maxPulses,
        'lit tracks': BoardLoad.maxLit,
        'chip texts': BoardLoad.chipTexts,
        'repaints': BoardLoad.repaints,
      };
    }

    final calm = await run(1); // 300 calls a second
    final flood = await run(40); // 12,000 calls a second
    // ignore: avoid_print
    print('calm:  $calm\nflood: $flood');

    // A budget for two seconds, whatever the rate.
    expect(flood['console updates'], lessThanOrEqualTo(12));
    expect(flood['pulses'], lessThanOrEqualTo(40));
    expect(flood['pulses at once'], lessThanOrEqualTo(14));
    expect(flood['lit tracks'], lessThanOrEqualTo(24));
    expect(flood['chip texts'], lessThanOrEqualTo(80));
    expect(flood['repaints'], lessThanOrEqualTo(125));
    // And the flood costs what the calm does.
    for (final k in calm.keys) {
      expect(
        flood[k],
        lessThanOrEqualTo(calm[k]! + 4),
        reason: '$k grows with the rate of calls',
      );
    }
    await a.close();
  });

  testWidgets('with no pulse traveling, the board repaints less', (
    tester,
  ) async {
    final a = await Harness.mount(
      tester,
      prefix: 'board_idle',
      demo: true,
      frame: true,
      size: const Size(1536, 745),
    );
    // Exploring, the app is never silent (the GPS reports every second), but
    // between one reading and the next there are only lights fading.
    await a.wait(const Duration(seconds: 3));
    BoardLoad.reset();
    const frames = 240;
    for (var f = 0; f < frames; f++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // ignore: avoid_print
    print('idle: ${BoardLoad.repaints} repaints in $frames frames');
    expect(BoardLoad.repaints, lessThan(frames * 0.75));
    await a.close();
  });
}
