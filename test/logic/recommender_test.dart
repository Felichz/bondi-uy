// The recommender: which options are shown, which one is recommended, and
// what each one is the pick for (the quick choices of the options screen).
//
// Two levels: hand-made cases that pin each rule, and 150 real OTP plans for
// random trips (test/fixtures/otp_plans_random.json, recorded from a local
// OTP when the app used it) checked against the same rules.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:bondi_uy/contract/model.dart';
import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/plan_format.dart';
import 'package:bondi_uy/logic/trip/recommender.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 11, 30, 11, 0);

/// An option arriving [arrives] minutes from now, with [buses] buses and
/// [walk] meters of walking.
PlannedTrip _option(
  String id, {
  required int arrives,
  int buses = 1,
  int walk = 400,
}) {
  // buses: 0 is a trip only on foot.
  final c = const Coordinate(-34.9, -56.16);
  Stop stop(String s) => Stop(id: s, name: s, coordinate: c);
  final legs = <Leg>[
    WalkLeg(
      id: '${id}w',
      geometry: [c, c],
      distanceMeters: walk,
      durationSeconds: 300,
    ),
    for (var i = 0; i < buses; i++) ...[
      WaitLeg(
        id: '${id}e$i',
        stop: stop('$id$i'),
        line: 'L$i',
        waitScheduledSeconds: 120,
      ),
      BusLeg(
        id: '${id}b$i',
        line: 'L$i',
        boarding: stop('$id$i'),
        alighting: stop('$id${i}x'),
        stopsIntermediate: const [],
        geometry: [c, c],
        distanceMeters: 2000,
        durationSeconds: 600,
      ),
    ],
  ];
  return PlannedTrip(
    TripOption(
      id: id,
      durationSeconds: arrives * 60,
      exit: _now,
      arrival: _now.add(Duration(minutes: arrives)),
      walkMeters: walk,
      transfers: buses == 0 ? 0 : buses - 1,
      recommended: false,
      legs: legs,
    ),
  );
}

Map<String, List<OptionEdge>> _edges(List<PlannedTrip> shown) => {
  for (final v in shown)
    if (v.option.edges.isNotEmpty) v.option.id: v.option.edges,
};

void main() {
  group('quick choices', () {
    test(
      'fastest with a transfer and a slower direct one: both are choices',
      () {
        final shown = sortAndRecommend([
          _option('fast', arrives: 30, buses: 2),
          _option('direct', arrives: 42),
        ], _now);
        expect(_edges(shown), {
          'fast': [OptionEdge.arrivesFirst],
          'direct': [OptionEdge.fewerTransfers],
        });
      },
    );

    test('one option best on everything: nothing to choose', () {
      final shown = sortAndRecommend([
        _option('best', arrives: 30, walk: 300),
        _option('other', arrives: 31, walk: 350),
      ], _now);
      expect(shown, hasLength(2));
      expect(_edges(shown), isEmpty);
    });

    test('walking less is a choice only when it saves 300 m or more', () {
      final small = sortAndRecommend([
        _option('fast', arrives: 30, walk: 700),
        _option('calm', arrives: 36, walk: 450),
      ], _now);
      expect(_edges(small), isEmpty, reason: '250 m saved is not a reason');

      final big = sortAndRecommend([
        _option('fast', arrives: 30, walk: 900),
        _option('calm', arrives: 36, walk: 400),
      ], _now);
      expect(_edges(big), {
        'fast': [OptionEdge.arrivesFirst],
        'calm': [OptionEdge.lessWalking],
      });
    });

    test('walking a bit more is worth arriving much earlier', () {
      // Found with a real plan (Malvin -> Plaza Independencia): the choice
      // pointed to an option walking 53 m less and arriving 19 minutes later.
      final shown = sortAndRecommend([
        _option('fast', arrives: 30, walk: 900),
        _option('near', arrives: 45, walk: 580),
        _option('least', arrives: 64, walk: 528),
      ], _now);
      expect(_edges(shown)['near'], [OptionEdge.lessWalking]);
      expect(_edges(shown).containsKey('least'), isFalse);
    });

    test('the less-walking pick still saves 300 m or more', () {
      // 'almost' walks close to the least and arrives earlier, but against
      // the fastest it saves only 260 m: not a reason to choose it.
      final shown = sortAndRecommend([
        _option('fast', arrives: 30, walk: 900),
        _option('almost', arrives: 31, walk: 640),
        _option('least', arrives: 50, walk: 528),
      ], _now);
      expect(_edges(shown)['least'], [OptionEdge.lessWalking]);
      expect(_edges(shown).containsKey('almost'), isFalse);
    });

    test('the direct one can also be the one that walks less', () {
      final shown = sortAndRecommend([
        _option('fast', arrives: 30, buses: 2, walk: 900),
        _option('direct', arrives: 40, walk: 300),
      ], _now);
      expect(_edges(shown), {
        'fast': [OptionEdge.arrivesFirst],
        'direct': [OptionEdge.fewerTransfers, OptionEdge.lessWalking],
      });
    });

    test('an option that loses on everything is never a choice', () {
      final shown = sortAndRecommend([
        _option('good', arrives: 30, walk: 400),
        _option('worse', arrives: 38, buses: 2, walk: 900),
      ], _now);
      expect(_edges(shown), isEmpty);
    });

    test('a criterion with an earlier, worse option still picks the best', () {
      // Two direct ones: the first to arrive of those is the direct choice.
      final shown = sortAndRecommend([
        _option('fast', arrives: 30, buses: 2),
        _option('direct-late', arrives: 50),
        _option('direct', arrives: 40),
      ], _now);
      expect(_edges(shown)['direct'], [OptionEdge.fewerTransfers]);
      expect(_edges(shown).containsKey('direct-late'), isFalse);
    });
  });

  // docs/prioridades-visuales.md (decisions of 2026-11-30): recommend for
  // someone who walks slowly unless they say they are in a hurry; a card
  // only for an option that gains something against the recommended one;
  // the extreme ones and the rest behind "Ver más opciones".
  group('what deserves a card', () {
    List<String> ids(List<PlannedTrip> l) => [for (final v in l) v.option.id];

    test('an option that gains nothing goes behind "Ver más"', () {
      final r = rankOptions([
        _option('good', arrives: 30, walk: 400),
        _option('worse', arrives: 38, buses: 2, walk: 900),
      ], _now);
      expect(ids(r.main), ['good']);
      expect(ids(r.more), ['worse']);
      expect(r.main.single.option.recommended, isTrue);
      expect(r.more.single.option.recommended, isFalse);
    });

    test('a gain is 3 min earlier, 150 m less walking or one bus less', () {
      final r = rankOptions([
        _option('rec', arrives: 40, walk: 400),
        _option('2min', arrives: 38, walk: 400),
        _option('140m', arrives: 41, walk: 260),
      ], _now);
      // Neither gains enough against the recommended one.
      expect(r.main, hasLength(1));
      final r2 = rankOptions([
        _option('rec', arrives: 40, walk: 400),
        _option('3min', arrives: 37, walk: 900),
      ], _now);
      expect(r2.main, hasLength(2));
    });

    test('one card for each reason to choose', () {
      // Two direct alternatives: only the better one is a card ("Un solo
      // ómnibus" twice would not tell them apart).
      final r = rankOptions([
        _option('rec', arrives: 30, buses: 2, walk: 400),
        _option('direct', arrives: 38, walk: 1000),
        _option('direct-later', arrives: 44, walk: 800),
      ], _now);
      expect(ids(r.main), ['rec', 'direct']);
      expect(r.main[1].option.edges, [OptionEdge.fewerTransfers]);
      expect(ids(r.more), contains('direct-later'));
    });

    test(
      'extreme options are never recommended, and wait behind "Ver más"',
      () {
        final r = rankOptions([
          _option('four-buses', arrives: 10, buses: 4, walk: 200),
          _option('on-foot', arrives: 20, buses: 0, walk: 2400),
          _option('normal', arrives: 45, walk: 400),
        ], _now);
        expect(ids(r.main), ['normal']);
        expect(ids(r.more).toSet(), {'four-buses', 'on-foot'});
      },
    );

    test('an alternative beaten on everything by another is not a card', () {
      // Found in a real plan: four direct ones, each walking more and
      // arriving later than the one before. Only the best of them is a card.
      final r = rankOptions([
        _option('rec', arrives: 30, buses: 2, walk: 500),
        _option('direct', arrives: 33, walk: 1200),
        _option('direct-worse', arrives: 41, walk: 1600),
        _option('direct-worst', arrives: 42, walk: 1700),
      ], _now);
      expect(ids(r.main), ['rec', 'direct']);
      expect(ids(r.more), containsAll(['direct-worse', 'direct-worst']));
    });

    test('a short trip on foot is not extreme', () {
      final r = rankOptions([
        _option('bus', arrives: 25, walk: 300),
        _option('on-foot', arrives: 22, buses: 0, walk: 1500),
      ], _now);
      expect(ids(r.main), contains('on-foot'));
    });

    test('walking little by default; arriving sooner if in a hurry', () {
      final trips = [
        _option('fast', arrives: 30, buses: 2, walk: 1300),
        _option('calm', arrives: 45, walk: 400),
      ];
      final slow = rankOptions(trips, _now);
      final hurry = rankOptions(
        trips,
        _now,
        preference: TripPreference.arriveSooner,
      );
      expect(slow.main.first.option.id, 'calm');
      expect(hurry.main.first.option.id, 'fast');
      // Either way the other one is a card: it gains something.
      expect(slow.main, hasLength(2));
      expect(hurry.main, hasLength(2));
    });
  });

  group('150 real OTP plans for random trips', () {
    final plans =
        (jsonDecode(
                  File(
                    'test/fixtures/otp_plans_random.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>)['plans']
            as List;

    var withChoices = 0;
    for (final (k, p) in plans.indexed) {
      final plan = p as Map<String, dynamic>;
      final raw = interpretPlanOtp(plan['data'] as Map<String, dynamic>);
      if (raw.isEmpty) continue;
      final shown = sortAndRecommend(raw, raw.first.option.exit);
      final options = [for (final v in shown) v.option];
      final edges = _edges(shown);
      if (edges.isNotEmpty) withChoices++;
      final where =
          '#$k ${plan['date']} ${plan['time']} ${plan['from']}→${plan['to']}';

      test(where, () {
        expect(options.where((o) => o.recommended), hasLength(1));

        // The cards: exactly one recommended, first; never an extreme one
        // if there is another; every other card gains something against it.
        for (final pref in TripPreference.values) {
          final r = rankOptions(raw, raw.first.option.exit, preference: pref);
          expect(r.main, isNotEmpty);
          final rec = r.main.first.option;
          expect(rec.recommended, isTrue);
          expect(
            [...r.main, ...r.more].where((v) => v.option.recommended),
            hasLength(1),
          );
          if ([...r.main, ...r.more].any((v) => !isExtreme(v.option))) {
            expect(isExtreme(rec), isFalse, reason: '${rec.lines}');
          }
          // No card is beaten on everything by another card.
          for (final v in r.main.skip(1)) {
            for (final w in r.main.skip(1)) {
              if (identical(v, w)) continue;
              final beaten =
                  !w.option.arrival.isAfter(v.option.arrival) &&
                  w.option.walkMeters <= v.option.walkMeters &&
                  w.option.transfers <= v.option.transfers &&
                  (w.option.arrival.isBefore(v.option.arrival) ||
                      w.option.walkMeters < v.option.walkMeters ||
                      w.option.transfers < v.option.transfers);
              expect(
                beaten,
                isFalse,
                reason: '${w.option.lines} beats ${v.option.lines}',
              );
            }
          }
          for (final v in r.main.skip(1)) {
            expect(v.option.edges, isNotEmpty, reason: 'a reason to choose');
            expect(
              gainsOver(v.option, rec),
              isTrue,
              reason: '${v.option.lines}',
            );
            expect(isExtreme(v.option), isFalse);
          }
        }

        // Each criterion has at most one pick, and it is among the shown.
        final all = [for (final o in options) ...o.edges];
        expect(
          all.toSet().length,
          all.length,
          reason: 'a criterion picked twice',
        );

        if (edges.isEmpty) {
          // Nothing to choose: among those that arrive first, one has the
          // fewest transfers and walks about the least (within the margin
          // the choices use).
          final arrival = options
              .map((o) => o.arrival)
              .reduce((a, b) => a.isBefore(b) ? a : b);
          final transfers = options.map((o) => o.transfers).reduce(math.min);
          final walk = options.map((o) => o.walkMeters).reduce(math.min);
          expect(
            options.any(
              (o) =>
                  o.arrival == arrival &&
                  o.transfers == transfers &&
                  o.walkMeters - walk < 300,
            ),
            isTrue,
            reason: 'options disagree but there is no choice',
          );
          return;
        }

        // The choices point to what they say.
        TripOption pick(OptionEdge e) =>
            options.firstWhere((o) => o.edges.contains(e));
        final fastest = pick(OptionEdge.arrivesFirst);
        expect(
          options.every((o) => !o.arrival.isBefore(fastest.arrival)),
          isTrue,
        );
        if (all.contains(OptionEdge.fewerTransfers)) {
          final o = pick(OptionEdge.fewerTransfers);
          expect(o.transfers, lessThan(fastest.transfers));
          expect(options.every((x) => x.transfers >= o.transfers), isTrue);
        }
        if (all.contains(OptionEdge.lessWalking)) {
          final o = pick(OptionEdge.lessWalking);
          expect(fastest.walkMeters - o.walkMeters, greaterThanOrEqualTo(300));
          // No option that also saves enough, and walks at most 150 m more,
          // arrives earlier.
          final least = options.map((x) => x.walkMeters).reduce(math.min);
          expect(
            [
              for (final x in options)
                if (x.arrival.isBefore(o.arrival) &&
                    x.walkMeters <= least + 150 &&
                    fastest.walkMeters - x.walkMeters >= 300)
                  '${x.lines} ${x.walkMeters} m ${x.arrival}',
            ],
            isEmpty,
            reason: 'picked ${o.lines} ${o.walkMeters} m ${o.arrival}',
          );
        }
        expect(
          edges.length,
          greaterThanOrEqualTo(2),
          reason: 'a lone choice is no choice',
        );
      });
    }

    test('choices are common, but not on every trip', () {
      // Measured with the local OTP: most random trips have options that win
      // on different criteria. If this collapses, the margins are off.
      expect(withChoices, greaterThan(plans.length * 0.3));
      expect(withChoices, lessThan(plans.length * 0.95));
    });
  });
}
