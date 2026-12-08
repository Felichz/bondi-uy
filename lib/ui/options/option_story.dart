// What each option is for, told in two lines the person can read without
// arithmetic (docs/prioridades-visuales.md, section 7):
//
//   line 1  what it gains, with the comparison inside:
//           "Caminás 260 m en lugar de 1,4 km"
//   line 2  what it costs, after "pero":
//           "pero cambiás de ómnibus una vez y llegás 6 min más tarde (08:55)"
//
// An option that another one beats on every count (it arrives no later,
// walks no more, changes bus no more) says so first, and what it loses,
// both lines about the card itself:
//
//   "Peor en todo que la del 60"
//   "Llegás 6 min más tarde y caminás 290 m más"
//
// so a card never reads as a gain against the recommended one while the
// card before it is better in everything. (Seen on a phone: "Hay una opción
// mejor en todo / Con la del 60 llegás..." on the 144's card read as if the
// card were the 60.) The other options compare
// themselves with the recommended one; the
// recommended one says what it is best at among all of them, and its weak
// point (another card that walks less, with its price). One gain, at most two costs, in the order the person cares about
// (walking, then changing bus, then time; or time first if in a hurry).
// What is the same in every option is not said.

import '../../contract/app_state.dart';
import '../formats.dart';
import '../texts/texts.dart';

class OptionStory {
  /// Line 1: what it gains (or, for the recommended one, what it is best at).
  final String headline;

  /// Line 2: what it costs, starting with "pero"; null when nothing.
  final String? cost;
  const OptionStory(this.headline, [this.cost]);

  @override
  String toString() => cost == null ? headline : '$headline / $cost';
}

/// Below these a difference is not worth saying (the same margins as the
/// logic's "gains something": 3 min, 150 m, a bus).
const _gainMinutes = 3, _gainMeters = 150;

/// A cost is worth saying from these.
const _costMinutes = 2, _costMeters = 100;

enum _Axis { walk, transfers, time }

List<_Axis> _order(TripPreference p) => switch (p) {
  TripPreference.walkLess => const [_Axis.walk, _Axis.transfers, _Axis.time],
  TripPreference.arriveSooner => const [
    _Axis.time,
    _Axis.transfers,
    _Axis.walk,
  ],
};

int _later(TripOption a, TripOption b) =>
    (a.arrival.difference(b.arrival).inSeconds / 60).round();

/// The story of [o] among [all] (the cards and the ones behind "Ver más"; one
/// of them is the recommended one).
OptionStory storyOf(
  TripOption o,
  List<TripOption> all, {
  TripPreference preference = TripPreference.walkLess,
}) {
  final rec = all.where((x) => x.recommended).firstOrNull ?? all.first;
  final order = _order(preference);
  final allDirect = all.every((x) => x.transfers == 0);
  if (identical(o, rec) || o.id == rec.id) {
    return _recommendedStory(o, all, order, allDirect);
  }
  final better = betterInEverything(o, all);
  if (better != null) return _outdoneStory(o, better, order);

  // Line 1: the first gain, in the person's order.
  String? gain;
  for (final axis in order) {
    gain = switch (axis) {
      _Axis.walk =>
        rec.walkMeters - o.walkMeters >= _gainMeters
            ? tx.storyWalkInstead(
              distance(o.walkMeters),
              distance(rec.walkMeters),
            )
            : null,
      _Axis.transfers =>
        o.transfers < rec.transfers
            ? (o.transfers == 0
                ? tx.storyDirect
                : tx.storyFewerChanges(o.transfers, rec.transfers))
            : null,
      _Axis.time =>
        -_later(o, rec) >= _gainMinutes
            ? tx.storyEarlier(minutes(-_later(o, rec)), time(o.arrival))
            : null,
    };
    if (gain != null) break;
  }
  // Line 2: up to two costs, in the same order.
  final costs =
      <(_Axis, String)?>[
        for (final axis in order)
          switch (axis) {
            _Axis.walk =>
              o.walkMeters - rec.walkMeters >= _costMeters
                  ? (
                    axis,
                    tx.costWalkInstead(
                      distance(o.walkMeters),
                      distance(rec.walkMeters),
                    ),
                  )
                  : null,
            _Axis.transfers =>
              o.transfers > rec.transfers
                  ? (axis, tx.costChanges(o.transfers, rec.transfers))
                  : null,
            _Axis.time =>
              _later(o, rec) >= _costMinutes
                  ? (
                    axis,
                    tx.costLater(minutes(_later(o, rec)), time(o.arrival)),
                  )
                  : null,
          },
      ].whereType<(_Axis, String)>().toList();
  if (gain != null) {
    return OptionStory(gain, _costLine([for (final c in costs) c.$2]));
  }
  // It gains nothing worth saying, and it is a card all the same (one swipe
  // away): line 1 says its first cost plainly, "You arrive 14 min later:
  // 13:59", instead of its arrival with the news below it after "but".
  if (costs.isEmpty) return OptionStory(tx.storyArrive(time(o.arrival)));
  final (axis, cost) = costs.first;
  final headline =
      axis == _Axis.time
          ? tx.storyLater(minutes(_later(o, rec)), time(o.arrival))
          : _capitalized(cost);
  return OptionStory(
    headline,
    _costLine([for (final c in costs.skip(1)) c.$2]),
  );
}

String _capitalized(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// An option among [all] that is at least as good as [o] in arrival, walking
/// and changes, and better in one of them (the first such, in [all]'s order:
/// the cards before the ones behind "Ver más").
TripOption? betterInEverything(TripOption o, List<TripOption> all) {
  for (final x in all) {
    if (x.id == o.id) continue;
    final notWorse =
        !x.arrival.isAfter(o.arrival) &&
        x.walkMeters <= o.walkMeters &&
        x.transfers <= o.transfers;
    final better =
        _later(o, x) >= 1 ||
        o.walkMeters - x.walkMeters >= _outdoneMeters ||
        x.transfers < o.transfers;
    if (notWorse && better) return x;
  }
  return null;
}

/// Less than this of walking is not "better" (GPS and street corners).
const _outdoneMeters = 50;

OptionStory _outdoneStory(TripOption o, TripOption x, List<_Axis> order) {
  final losses =
      <String?>[
        for (final axis in order)
          switch (axis) {
            _Axis.walk =>
              o.walkMeters - x.walkMeters >= _outdoneMeters
                  ? tx.outWalkMore(distance(o.walkMeters - x.walkMeters))
                  : null,
            _Axis.transfers =>
              x.transfers < o.transfers ? tx.outMoreChanges : null,
            _Axis.time =>
              _later(o, x) >= 1 ? tx.outLater(minutes(_later(o, x))) : null,
          },
      ].whereType<String>();
  return OptionStory(tx.outdoneBy(x.lines), tx.outdoneCost(losses));
}

OptionStory _recommendedStory(
  TripOption rec,
  List<TripOption> all,
  List<_Axis> order,
  bool allDirect,
) {
  final others = [
    for (final x in all)
      if (x.id != rec.id) x,
  ];
  if (others.isEmpty) return OptionStory(tx.storyArrive(time(rec.arrival)));
  final leastWalk = others.every((x) => x.walkMeters >= rec.walkMeters - 50);
  final first = others.every((x) => _later(x, rec) >= -1);
  final direct = rec.transfers == 0 && !allDirect;

  // Line 1: what it is best at, in the person's order; "without changing"
  // added when it is direct and not every option is.
  String? best;
  for (final axis in order) {
    best = switch (axis) {
      _Axis.walk =>
        leastWalk ? tx.recLeastWalk(distance(rec.walkMeters)) : null,
      _Axis.time => first ? tx.recFirst(time(rec.arrival)) : null,
      _Axis.transfers => null,
    };
    if (best != null) break;
  }
  final String headline;
  if (best != null) {
    headline = direct ? tx.withoutChanging(best) : best;
  } else if (direct) {
    headline = tx.storyDirect;
  } else {
    headline = tx.storyArrive(time(rec.arrival));
  }

  // Line 2: its weak points, said plainly (no option is perfect).
  final earliest = others
      .where((x) => -_later(x, rec) >= _gainMinutes)
      .map((x) => -_later(x, rec))
      .fold(0, (a, b) => a > b ? a : b);
  final fewer = others.any((x) => x.transfers < rec.transfers);
  final saysWalk = best == tx.recLeastWalk(distance(rec.walkMeters));
  // The card behind the "Caminar menos" button: its price, so the person
  // knows whether it is worth a look.
  final walksLess =
      others
          .where(
            (x) =>
                x.edges.contains(OptionEdge.lessWalking) &&
                rec.walkMeters - x.walkMeters >= _gainMeters,
          )
          .firstOrNull;
  final weak =
      <String?>[
        for (final axis in order)
          switch (axis) {
            // Already said when line 1 is "the least walking: 1,3 km".
            _Axis.walk =>
              walksLess != null
                  ? tx.costOtherWalks(
                    distance(walksLess.walkMeters),
                    _later(walksLess, rec) >= _costMinutes
                        ? minutes(_later(walksLess, rec))
                        : null,
                  )
                  : walkIsLong(rec.walkMeters) && !saysWalk
                  ? tx.costWalk(distance(rec.walkMeters))
                  : null,
            _Axis.transfers =>
              rec.transfers > 0 && fewer
                  ? tx.costChanges(rec.transfers, 0)
                  : null,
            _Axis.time =>
              earliest > 0 ? tx.costOtherEarlier(minutes(earliest)) : null,
          },
      ].whereType<String>().toList();
  return OptionStory(headline, _costLine(weak));
}

/// Line 2 must read at a glance: two costs only if together they stay
/// short (about two lines on a narrow phone); otherwise the first one.
const _maxCostLine = 64;

String? _costLine(List<String> costs) {
  if (costs.isEmpty) return null;
  final two = tx.but(costs.take(2));
  return two.length <= _maxCostLine ? two : tx.but(costs.take(1));
}
