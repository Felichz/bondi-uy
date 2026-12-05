import 'dart:async';

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/logic/app_controller.dart';
import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/simulation/recording.dart';
import 'package:bondi_uy/logic/trip/recommender.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixture.dart';

const _origin = Coordinate(-34.902448, -56.12828);
const _square = Place(
  id: 'plaza',
  name: 'Plaza Independencia',
  coordinate: Coordinate(-34.906971, -56.19946),
);

class _Location implements LocationSource {
  final c = StreamController<LocationSample>.broadcast();
  LocationPermissionState permission = LocationPermissionState.granted;
  @override
  Future<LocationPermissionState> ensurePermission() async => permission;
  @override
  Future<LocationSample?> current() async =>
      LocationSample(coordinate: _origin, moment: DateTime(2026));
  @override
  Stream<LocationSample> follow() => c.stream;
}

class _Places implements PlaceSearcher {
  final requests = <String>[];
  @override
  Future<List<Place>> suggestions(String text, {Coordinate? near}) async {
    requests.add(text);
    return [_square];
  }
}

class _Arrivals implements ArrivalSource {
  final requests = <String>[];
  List<StopArrival> answer = const [];
  @override
  Future<List<StopArrival>> arrivals(String idStop) async {
    requests.add(idStop);
    return answer;
  }
}

class _Catalog implements NetworkCatalog {
  @override
  Future<List<NetworkStop>> stops() async => const [
    NetworkStop(
      stop: Stop(
        id: '5296',
        name: 'Rbla Armenia',
        coordinate: Coordinate(-34.8973, -56.1146),
      ),
      lines: ['D1', '104'],
    ),
  ];
  @override
  Future<List<Coordinate>?> shape(String shapeId) async =>
      shapeFromAsset(shapeId);
}

void main() {
  late _Location location;
  late _Places places;
  late _Arrivals arrivals;

  AppController create() {
    location = _Location();
    places = _Places();
    arrivals = _Arrivals();
    return AppController(
      planner: RecordingPlanner.fromFixture(fixture()),
      arrivals: arrivals,
      places: places,
      catalog: _Catalog(),
      location: location,
      clock: () => DateTime(2026, 9, 28, 18),
    );
  }

  test('start: loads stops and location', () {
    fakeAsync((f) {
      final c = create()..start();
      f.flushMicrotasks();
      expect(c.state.stops, hasLength(1));
      expect(c.state.location.status, LocationStatus.available);
      expect(c.state.location.coordinate, _origin);
      c.dispose();
    });
  });

  test('placing the user (simulated mode) moves them, only while exploring', () {
    fakeAsync((f) {
      final placed = <Coordinate>[];
      AppController controller({void Function(Coordinate)? onPlaceUser}) =>
          AppController(
            planner: RecordingPlanner.fromFixture(fixture()),
            arrivals: _Arrivals(),
            places: _Places(),
            catalog: _Catalog(),
            location: _Location(),
            clock: () => DateTime(2026, 9, 28, 18),
            onPlaceUser: onPlaceUser,
          );

      // Real use: no hook, so the UI does not offer it and it does nothing.
      final real = controller()..start();
      f.flushMicrotasks();
      expect(real.state.canPlaceUser, isFalse);
      final before = real.state.location.coordinate;
      real.placeUser(const Coordinate(-34.9, -56.16));
      expect(real.state.location.coordinate, before);

      final c = controller(onPlaceUser: placed.add)..start();
      f.flushMicrotasks();
      expect(c.state.canPlaceUser, isTrue);
      const here = Coordinate(-34.9058, -56.1913);
      c.placeUser(here);
      expect(placed, [here]);
      expect(c.state.location.coordinate, here);
      expect(c.state.location.status, LocationStatus.available);
    });
  });

  test('no permission: withoutPermission state and GPS is not followed', () {
    fakeAsync((f) {
      final c = create();
      location.permission = LocationPermissionState.denied;
      c.start();
      f.flushMicrotasks();
      expect(c.state.location.status, LocationStatus.withoutPermission);
      expect(c.state.location.coordinate, isNull);
      c.dispose();
    });
  });

  test('debounced suggestions: only the last text is queried', () {
    fakeAsync((f) {
      final c = create();
      for (final t in ['p', 'pl', 'pla', 'plaz', 'plaza']) {
        c.writeQuery(SearchField.destination, t);
        f.elapse(const Duration(milliseconds: 100));
      }
      expect(c.state.search.statusSuggestions, SuggestionsStatus.loading);
      f.elapse(const Duration(milliseconds: 400));
      expect(places.requests, ['plaza']);
      expect(c.state.search.suggestions.single.name, 'Plaza Independencia');
      expect(c.state.search.statusSuggestions, SuggestionsStatus.ready);
      c.dispose();
    });
  });

  test(
    'choose destination, search: options with exactly one recommended and ETAs',
    () {
      fakeAsync((f) {
        final c = create()..start();
        f.flushMicrotasks();
        c.choosePlace(SearchField.destination, _square);
        c.searchTrips();
        expect((c.state.phase as OptionsPhase).status, OptionsStatus.loading);
        f.flushMicrotasks();
        final phase = c.state.phase as OptionsPhase;
        expect(phase.status, OptionsStatus.ready);
        expect(phase.options.where((o) => o.recommended), hasLength(1));
        expect(phase.options.first.recommended, isTrue);
        expect(phase.origin, _origin);
        // ETAs are requested for the boarding stops (without repeating).
        expect(arrivals.requests.toSet().length, arrivals.requests.length);
        c.dispose();
      });
    },
  );

  test('swap: "My location" is never at both ends', () {
    final c = create();
    c.choosePlace(SearchField.destination, _square);
    c.swapOriginAndDestination();
    expect(c.state.search.origin, const ChosenPlace(_square));
    expect(c.state.search.destination, const MyLocation());
    c.useMyLocation(SearchField.origin);
    expect(c.state.search.origin, const MyLocation());
    expect(c.state.search.destination, isNull);
    c.dispose();
  });

  test('search without destination shows a notice and keeps the phase', () {
    final c = create();
    c.searchTrips();
    expect(c.state.notice?.type, NoticeType.missingDestination);
    expect(c.state.phase, isA<ExplorePhase>());
    c.dispose();
  });

  test(
    'trip: polling follows the current step wait and stops on board the bus',
    () {
      fakeAsync((f) {
        final c = create()..start();
        f.flushMicrotasks();
        c.choosePlace(SearchField.destination, _square);
        c.searchTrips();
        f.flushMicrotasks();
        final option = (c.state.phase as OptionsPhase).options.firstWhere(
          (o) => o.lines.isNotEmpty,
        );
        final wait = option.legs.whereType<WaitLeg>().first;
        // A bus that can still be caught after the walk to the stop.
        final catchable =
            (option.legs.first as WalkLeg).durationSeconds ~/ 60 + 4;
        arrivals.answer = [
          StopArrival(
            BusArrival(line: wait.line, minutes: catchable, live: true),
            vehicle: '1',
          ),
        ];
        arrivals.requests.clear();
        c.startTrip(option.id);
        f.elapse(const Duration(seconds: 1));
        expect(arrivals.requests, contains(wait.stop.id));
        var trip = c.state.phase as TripPhase;
        expect(trip.busExpected?.minutes, catchable);
        // Confirm manually until on board the bus.
        while ((c.state.phase as TripPhase).currentLeg is! BusLeg) {
          c.confirmCurrentStep();
          f.elapse(const Duration(milliseconds: 10));
        }
        trip = c.state.phase as TripPhase;
        expect(
          trip.busExpected,
          isNull,
          reason: 'on board the bus, the bus is the user',
        );
        arrivals.requests.clear();
        f.elapse(const Duration(seconds: 30));
        final hasAnotherWait = trip.option.legs
            .skip(trip.currentStep)
            .any((t) => t is WaitLeg);
        if (!hasAnotherWait) expect(arrivals.requests, isEmpty);
        c.finishTrip();
        expect(c.state.phase, isA<ExplorePhase>());
        c.dispose();
      });
    },
  );

  // docs/prioridades-visuales.md, decisions of 2026-11-30.
  group('options', () {
    AppController searched(FakeAsync f) {
      final c = create()..start();
      f.flushMicrotasks();
      c.choosePlace(SearchField.destination, _square);
      c.searchTrips();
      f.flushMicrotasks();
      return c;
    }

    test('only the ones that gain something are cards; "Ver más" adds the '
        'rest', () {
      fakeAsync((f) {
        final c = searched(f);
        var phase = c.state.phase as OptionsPhase;
        // The D1 beats every other option of this plan on everything.
        expect(phase.options.map((o) => o.lines), [
          ['D1'],
        ]);
        expect(phase.more, isNotEmpty);
        final total = phase.options.length + phase.more.length;
        c.showMoreOptions();
        f.flushMicrotasks();
        phase = c.state.phase as OptionsPhase;
        expect(phase.options, hasLength(total));
        expect(phase.more, isEmpty);
        expect(phase.options.where((o) => o.recommended), hasLength(1));
        expect(phase.options.first.recommended, isTrue);
        expect(
          phase.options.skip(1).expand((o) => o.edges),
          isEmpty,
          reason: 'what was behind "Ver más" is never a pick',
        );
        c.dispose();
      });
    });

    test('a bus you cannot catch gives way to the next one, and the trip '
        'arrives that much later', () {
      fakeAsync((f) {
        final c = searched(f);
        final base = (c.state.phase as OptionsPhase).options.first;
        final walk = minutesToFirstBus(base);
        expect(walk, greaterThan(2), reason: 'there is a walk to the stop');
        final line = base.firstBus!.line;
        arrivals.answer = [
          StopArrival(
            BusArrival(line: line, minutes: 1, live: false),
            vehicle: 'a',
          ),
          StopArrival(
            BusArrival(line: line, minutes: 30, live: false),
            vehicle: 'b',
          ),
        ];
        c.focusOption(base.id);
        f.flushMicrotasks();
        final o = (c.state.phase as OptionsPhase).options.first;
        expect(o.nextBus?.minutes, 30, reason: 'the one in 1 min is gone');
        final now = DateTime(2026, 9, 28, 18);
        final late = now
            .add(const Duration(minutes: 30))
            .difference(base.exit.add(plannedBoarding(base)));
        expect(
          o.arrival,
          late.inSeconds > 60 ? base.arrival.add(late) : base.arrival,
        );
        expect(o.arrival.isBefore(base.arrival), isFalse);
        c.dispose();
      });
    });

    test('walking to the stop, the bus shown is one you can still catch', () {
      // Seen in the web videos: "Apurate: el D1 llega antes" for a bus in
      // 1 min with 3 min still to walk. That one is gone; the next one is
      // the bus.
      fakeAsync((f) {
        final c = searched(f);
        final option = (c.state.phase as OptionsPhase).options.first;
        final walk = option.legs.first as WalkLeg;
        expect(walk.durationSeconds, greaterThan(120));
        final line = option.firstBus!.line;
        arrivals.answer = [
          StopArrival(
            BusArrival(line: line, minutes: 1, live: false),
            vehicle: 'gone',
          ),
          StopArrival(
            BusArrival(line: line, minutes: 20, live: false),
            vehicle: 'yours',
          ),
        ];
        c.startTrip(option.id);
        f.elapse(const Duration(seconds: 1));
        final trip = c.state.phase as TripPhase;
        expect(trip.currentLeg, isA<WalkLeg>());
        expect(trip.busExpected?.minutes, 20);
        c.dispose();
      });
    });

    test('the preference is kept and ranks again', () {
      fakeAsync((f) {
        final c = searched(f);
        expect(c.state.preference, TripPreference.walkLess);
        c.choosePreference(TripPreference.arriveSooner);
        f.flushMicrotasks();
        expect(c.state.preference, TripPreference.arriveSooner);
        final phase = c.state.phase as OptionsPhase;
        expect(phase.status, OptionsStatus.ready);
        expect(phase.options.where((o) => o.recommended), hasLength(1));
        c.dispose();
      });
    });
  });

  test('queried stop: sorted arrivals and close', () {
    fakeAsync((f) {
      final c = create()..start();
      f.flushMicrotasks();
      arrivals.answer = const [
        StopArrival(BusArrival(line: '104', minutes: 9, live: false)),
        StopArrival(BusArrival(line: 'D1', minutes: 2, live: true)),
      ];
      c.queryStop('5296');
      expect(c.state.stopQueried?.status, QueryStatus.loading);
      f.flushMicrotasks();
      final p = c.state.stopQueried!;
      expect(p.status, QueryStatus.ready);
      expect(p.arrivals.map((l) => l.line), ['D1', '104']);
      c.closeStop();
      expect(c.state.stopQueried, isNull);
      arrivals.requests.clear();
      f.elapse(const Duration(minutes: 1));
      expect(arrivals.requests, isEmpty, reason: 'no polling after closing');
      c.dispose();
    });
  });
}
