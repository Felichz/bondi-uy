// Sorts, cleans up and picks the recommended option.
//
// What weighs most depends on the person (`TripPreference`). By default the
// "grandma test": walking little and changing bus little weigh as much as
// arriving early (docs/prioridades-visuales.md, decision of 2026-11-30). For
// someone in a hurry, arriving sooner. OTP usually returns the same
// combination of lines at several times: the one that arrives earlier is kept.
//
// Not every option deserves a card: one that gains nothing against the
// recommended one, or an extreme one (three transfers or more, a long trip
// only on foot), goes behind "Ver más opciones" ([rankOptions]).
//
// The recommended one is a guess for everybody. When the options disagree
// (one arrives first, another is direct, another walks less), each one is
// marked with what it is the pick for, so the user chooses by their own
// criterion. An option that loses on everything is still shown (as a
// fallback if its rival does not come, or for what the app does not weigh,
// like a diferencial line's fare), but it is never a choice.

import 'dart:math' as math;

import '../../contract/model.dart';
import '../ports.dart';

class RecommendationWeights {
  /// Equivalent minutes of penalty for each transfer.
  final double byTransfer;

  /// Meters of "free" walking before penalizing.
  final double walkFree;

  /// Penalty minutes for each extra 100 m of walking.
  final double byHundredMeters;

  const RecommendationWeights({
    this.byTransfer = 7,
    this.walkFree = 500,
    this.byHundredMeters = 1.5,
  });

  /// Walking little and changing little: each 100 m beyond 300 m weighs
  /// like 3 minutes (someone slow walks 100 m in about 1.5 min, and it tires),
  /// a transfer like 10 (a stop to find, a second wait, a second bus to
  /// recognize).
  static const walkLess = RecommendationWeights(
    byTransfer: 10,
    walkFree: 300,
    byHundredMeters: 3,
  );

  /// In a hurry: arriving is what counts; walking and changing, a little.
  static const arriveSooner = RecommendationWeights(
    byTransfer: 5,
    walkFree: 600,
    byHundredMeters: 1,
  );

  static RecommendationWeights of(TripPreference p) => switch (p) {
    TripPreference.walkLess => walkLess,
    TripPreference.arriveSooner => arriveSooner,
  };
}

/// Cost of an option in "perceived minutes".
double costOption(
  TripOption o,
  DateTime now, [
  RecommendationWeights p = const RecommendationWeights(),
]) {
  final minutesUntilArrive = o.arrival.difference(now).inSeconds / 60.0;
  final extraWalk =
      (o.walkMeters - p.walkFree).clamp(0, double.infinity) / 100.0;
  return minutesUntilArrive +
      o.transfers * p.byTransfer +
      extraWalk * p.byHundredMeters;
}

List<PlannedTrip> sortAndRecommend(
  List<PlannedTrip> trips,
  DateTime now, {
  int max = 6,
  RecommendationWeights weights = const RecommendationWeights(),
}) {
  // 1) Deduplicate by sequence of lines + stops.
  final bySignature = <String, PlannedTrip>{};
  for (final v in trips) {
    final signature = _signature(v.option);
    final previous = bySignature[signature];
    if (previous == null ||
        v.option.arrival.isBefore(previous.option.arrival)) {
      bySignature[signature] = v;
    }
  }
  // 2) Sort by cost.
  final list =
      bySignature.values.toList()..sort(
        (a, b) => costOption(
          a.option,
          now,
          weights,
        ).compareTo(costOption(b.option, now, weights)),
      );
  final top = list.take(max).toList();
  // 3) Exactly one recommended: the first one. And what each one is the
  // pick for, among the ones shown.
  final edges = edgesOf([for (final v in top) v.option]);
  return [
    for (var i = 0; i < top.length; i++)
      PlannedTrip(
        top[i].option.withRecommended(
          i == 0,
          edges: edges[top[i].option.id] ?? const [],
        ),
        shapeByLeg: top[i].shapeByLeg,
      ),
  ];
}

/// The options split in two: the ones worth a card, and the ones behind "Ver
/// más opciones".
class OptionsRanking {
  /// The recommended one first, then the ones that gain something against
  /// it (with what each one is the pick for).
  final List<PlannedTrip> main;
  final List<PlannedTrip> more;
  const OptionsRanking(this.main, this.more);
}

/// An option is worth a card only if, against the recommended one, it
/// arrives this much earlier, walks this much less, or changes bus fewer
/// times.
const gainMinutes = 3, gainMeters = 150;

/// Extreme: three transfers or more (four buses), or only on foot for more
/// than 2 km. Shown only on request.
bool isExtreme(TripOption o) =>
    o.transfers >= 3 || (o.firstBus == null && o.walkMeters > 2000);

/// Whether [o] gains anything against [reference].
bool gainsOver(TripOption o, TripOption reference) =>
    reference.arrival.difference(o.arrival).inSeconds >= gainMinutes * 60 ||
    reference.walkMeters - o.walkMeters >= gainMeters ||
    o.transfers < reference.transfers;

/// Ranks for [preference], recommends one (never an extreme one if there is
/// another), and keeps on cards only the ones that gain something against
/// it; the rest go behind "Ver más opciones".
OptionsRanking rankOptions(
  List<PlannedTrip> trips,
  DateTime now, {
  TripPreference preference = TripPreference.walkLess,
  int maxMain = 5,
  int maxMore = 8,
}) {
  final sorted = sortAndRecommend(
    trips,
    now,
    max: maxMain + maxMore,
    weights: RecommendationWeights.of(preference),
  );
  if (sorted.isEmpty) return const OptionsRanking([], []);
  final best = sorted.firstWhere(
    (v) => !isExtreme(v.option),
    orElse: () => sorted.first,
  );
  // Candidates: the recommended one and the ones that gain something
  // against it (never an extreme one). A card for each reason to choose:
  // the pick of each criterion (arrives first, fewer changes, less walking),
  // so two cards never compete for the same reason and the cards are
  // exactly what the quick choices name.
  final candidates = [
    best,
    for (final v in sorted)
      if (!identical(v, best) &&
          !isExtreme(v.option) &&
          gainsOver(v.option, best.option))
        v,
  ];
  final picks = edgesOf([for (final v in candidates) v.option]);
  final main =
      <PlannedTrip>[
        best,
        for (final v in candidates.skip(1))
          if (picks.containsKey(v.option.id)) v,
      ].take(maxMain).toList();
  final more = [
    for (final v in sorted)
      if (!main.contains(v)) v,
  ];
  final edges = edgesOf([for (final v in main) v.option]);
  PlannedTrip mark(PlannedTrip v, bool recommended, List<OptionEdge> e) =>
      PlannedTrip(
        v.option.withRecommended(recommended, edges: e),
        shapeByLeg: v.shapeByLeg,
      );
  return OptionsRanking(
    [
      for (final v in main)
        mark(v, identical(v, best), edges[v.option.id] ?? const []),
    ],
    [for (final v in more.take(maxMore)) mark(v, false, const [])],
  );
}

/// Minutes of walking before the first bus: a bus that passes sooner than
/// this cannot be caught.
double minutesToFirstBus(TripOption o) {
  var s = 0;
  for (final l in o.legs) {
    if (l is BusLeg) break;
    if (l is WalkLeg) s += l.durationSeconds;
  }
  return s / 60;
}

/// When the plan has you boarding the first bus, counted from [TripOption.exit].
Duration plannedBoarding(TripOption o) {
  var s = 0;
  for (final l in o.legs) {
    if (l is BusLeg) break;
    s += switch (l) {
      WalkLeg(:final durationSeconds) => durationSeconds,
      WaitLeg(:final waitScheduledSeconds) => waitScheduledSeconds,
      BusLeg() => 0,
    };
  }
  return Duration(seconds: s);
}

/// Walking less is offered as a choice only from this many meters saved;
/// among those that save that much and walk about the least (a difference of
/// 150 m is not worth arriving later for), the first to arrive.
const _worthWalkingLess = 300;
const _aboutTheLeast = 150;

/// Which option is the pick for each criterion, by option id. Empty when
/// one option is the pick for all of them: then there is nothing to choose.
Map<String, List<OptionEdge>> edgesOf(List<TripOption> options) {
  if (options.length < 2) return const {};
  int byArrival(TripOption a, TripOption b) {
    final c = a.arrival.compareTo(b.arrival);
    if (c != 0) return c;
    final t = a.transfers.compareTo(b.transfers);
    return t != 0 ? t : a.walkMeters.compareTo(b.walkMeters);
  }

  final sorted = [...options]..sort(byArrival);
  final fastest = sorted.first;
  final picks = <OptionEdge, TripOption>{OptionEdge.arrivesFirst: fastest};

  final fewest = sorted.map((o) => o.transfers).reduce(math.min);
  if (fewest < fastest.transfers) {
    // The first to arrive among those with the fewest transfers.
    picks[OptionEdge.fewerTransfers] = sorted.firstWhere(
      (o) => o.transfers == fewest,
    );
  }

  final leastWalk = sorted.map((o) => o.walkMeters).reduce(math.min);
  if (fastest.walkMeters - leastWalk >= _worthWalkingLess) {
    picks[OptionEdge.lessWalking] = sorted.firstWhere(
      (o) =>
          o.walkMeters <= leastWalk + _aboutTheLeast &&
          fastest.walkMeters - o.walkMeters >= _worthWalkingLess,
    );
  }

  if (picks.values.every((o) => identical(o, fastest))) return const {};
  final out = <String, List<OptionEdge>>{};
  for (final MapEntry(key: edge, value: o) in picks.entries) {
    (out[o.id] ??= []).add(edge);
  }
  return out;
}

String _signature(TripOption o) {
  final buses = [
    for (final t in o.legs)
      if (t is BusLeg) '${t.line}@${t.boarding.id}>${t.alighting.id}',
  ];
  return buses.isEmpty ? 'walk' : buses.join('|');
}

/// Main warning for an option, if applicable.
NoticeOption? noticeOfOption(TripOption o, {BusArrival? next}) {
  final firstWalk = o.legs.first is WalkLeg ? o.legs.first as WalkLeg : null;
  if (next != null && firstWalk != null) {
    final minutesWalking = firstWalk.durationSeconds / 60.0;
    if (next.minutes < minutesWalking - 0.5) {
      return NoticeOption.firstBusMayNotReach;
    }
  }
  if (o.walkMeters > 1500) return NoticeOption.longWalk;
  // Transfer waits (not the first one) of less than one minute.
  final waits = o.legs.whereType<WaitLeg>().skip(1);
  if (waits.any((e) => e.waitScheduledSeconds < 60)) {
    return NoticeOption.transferAdjusted;
  }
  return null;
}
