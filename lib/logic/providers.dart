// Composition of the logic layer and access point for the UI.
//
// The UI only uses `appStateProvider` (reads AppState) and `appActionsProvider`
// (invokes AppActions). Everything else is internal to the logic.
//
// Execution mode (`--dart-define=BONDI_MODO=...`):
//   real      phone GPS. Trips are planned on the phone (assets/planner, see
//             docs/planner.md); with `--dart-define=PLANNER=otp` they come
//             from OTP: `BACKEND_URL` if set (through our backend), else
//             `OTP_URL`. The buses and address search use `BACKEND_URL` when
//             it is set, and public Photon and no live buses otherwise
//             (development) (default)
//   demo      no servers: real trips recorded from Malvín to several
//             destinations, the user and the buses move on their own, with
//             time accelerated (default on the web). Reports its calls
//             (traces) so the web presentation can show the app from inside
//   simulado  trips planned on the phone (OTP with PLANNER=otp), but the
//             user and the buses move on their own; a long press on the map
//             puts the user there
//   grabado   no network: a single recorded OTP plan + simulated world (tests)

import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show AppLifecycleListener, WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contract/app_state.dart';
import '../contract/providers.dart';
import '../contract/traces.dart';
import 'app_controller.dart';
import 'ports.dart';
import 'traced.dart';
import 'services/catalog_assets.dart';
import 'services/places.dart';
import 'services/backend.dart';
import 'services/otp.dart';
import 'services/gps_location.dart';
import 'services/local_planner.dart';
import 'simulation/demo.dart';
import 'simulation/recording.dart';
import 'simulation/simulated_world.dart';

enum AppMode { real, demo, simulated, recorded }

AppMode modeFromEnvironment() => switch (const String.fromEnvironment(
  'BONDI_MODO',
)) {
  'demo' => AppMode.demo,
  'simulado' => AppMode.simulated,
  'grabado' => AppMode.recorded,
  'real' => AppMode.real,
  // On the web there is no reliable GPS or own servers: demo.
  _ => kIsWeb ? AppMode.demo : AppMode.real,
};

/// Origin of the simulated user (by default, the one from the recorded fixture).
const _originSimulated = Coordinate(-34.902448, -56.12828);

const fixtureRecorded = 'test/fixtures/trip_saldanha_plaza_otp_v2.json';

final appModeProvider = Provider<AppMode>((_) => modeFromEnvironment());

/// `--dart-define=PLANNER=otp`: the real mode plans trips with OTP instead of
/// the on-device planner.
const plannerOtp = String.fromEnvironment('PLANNER') == 'otp';

/// Calls between pieces, demo only (not listening to them costs nothing).
final tracesLogicProvider = Provider<Traces?>((ref) {
  if (ref.watch(appModeProvider) != AppMode.demo) return null;
  final t = Traces();
  ref.onDispose(t.close);
  return t;
});

final appControllerProvider = StateNotifierProvider<AppController, AppState>((
  ref,
) {
  final mode = ref.watch(appModeProvider);
  final catalog = CatalogAssets();
  switch (mode) {
    case AppMode.real:
      final backend = backendUrl.isNotEmpty;
      if (backend) warmBackend(backendUrl);
      final foreground = _foreground(ref);
      return AppController(
        planner:
            plannerOtp
                ? (backend ? PlannerOtp.backend(backendUrl) : PlannerOtp())
                : PlannerLocal(catalog: catalog),
        arrivals:
            backend
                ? ForegroundArrivals(BackendArrivals(backendUrl), foreground)
                : const _WithoutArrivals(),
        places:
            backend
                ? PhotonPlaces.backend(backendUrl)
                : searcherPlacesByDefault(),
        catalog: catalog,
        location: GpsLocation(),
      );
    case AppMode.demo:
      return createControllerDemo(
        world: SimulatedWorld(
          catalog: catalog,
          positionInitial: houseDemo,
          // The demo sets the scale according to the trip's pace (EscalasDemo).
          p: const SimulationParams(velocity: 1),
        ),
        catalog: catalog,
        traces: ref.watch(tracesLogicProvider),
      );
    case AppMode.simulated:
    case AppMode.recorded:
      final world = SimulatedWorld(
        catalog: catalog,
        positionInitial: _originSimulated,
        p: const SimulationParams(velocity: _velocitySimulated),
      );
      final base =
          mode == AppMode.recorded
              ? _PlannerOfAsset(fixtureRecorded)
              : plannerOtp
              ? PlannerOtp()
              : PlannerLocal(catalog: catalog);
      final plan = SimulatedPlanner(base, world);
      final c = AppController(
        planner: plan,
        arrivals: SimulatedArrivals(world),
        places:
            mode == AppMode.simulated
                ? searcherPlacesByDefault()
                : FixedPlaces.montevideo,
        catalog: catalog,
        location: SimulatedLocation(world),
        clock: world.now,
        config: LogicConfig(
          pollBus: Duration(milliseconds: (10000 / _velocitySimulated).round()),
        ),
        onStartTrip: (o) => world.traverse(o, plan.shapesOf(o.id)),
        // A step confirmed by hand ("Ya estoy en la parada", "Ya subí"): the
        // simulated person does it too, as in the demo; before, the app went
        // on and the person stayed behind.
        onConfirmStep: world.confirmStep,
        onFinishTrip: world.stop,
        // Long press on the map: "I am here" (development). The recorded
        // plan only leaves from its own origin.
        onPlaceUser:
            mode == AppMode.simulated
                ? (c) {
                  world.stop();
                  world.positionInitial = c;
                }
                : null,
      );
      // Only the trip runs fast. Looking at the options, time passes as it
      // does in the street: the first bus is set to arrive a minute and a
      // half after you can reach its stop, and at 6x that was 15 seconds of
      // looking (the bus left without you, seen on a phone).
      c.addListener((s) {
        final f = s.phase;
        final v =
            f is TripPhase && f.status == TripStatus.inProgress
                ? _velocitySimulated
                : 1.0;
        if (v != world.velocity) world.velocity = v;
      }, fireImmediately: false);
      return c;
  }
});

/// How fast a trip runs in `simulado`.
const _velocitySimulated = 6.0;

/// Connects the contract with this logic layer (use at the composition root:
/// `ProviderScope(overrides: overridesLogica)`).
final overridesLogic = <Override>[
  appStateProvider.overrideWith((ref) => ref.watch(appControllerProvider)),
  appActionsProvider.overrideWith((ref) {
    final actions = ref.watch(appControllerProvider.notifier);
    final traces = ref.watch(tracesLogicProvider);
    return traces == null ? actions : TracedActions(actions, traces);
  }),
  tracesProvider.overrideWith((ref) => ref.watch(tracesLogicProvider)),
];

/// Whether the app is on screen. Coming back to it after a while also wakes
/// OTP up, which Cloud Run may have stopped meanwhile.
bool Function() _foreground(Ref ref) {
  final screen = OnScreen();
  final listener = AppLifecycleListener(
    binding: WidgetsBinding.instance,
    onStateChange: (s) {
      if (screen.change(s) && backendUrl.isNotEmpty) warmBackend(backendUrl);
    },
  );
  ref.onDispose(listener.dispose);
  return () => screen.visible;
}

class _WithoutArrivals implements ArrivalSource {
  const _WithoutArrivals();
  @override
  Future<List<StopArrival>> arrivals(String idStop) async => const [];
}

class _PlannerOfAsset implements TripPlanner {
  final String asset;
  RecordingPlanner? _plan;
  _PlannerOfAsset(this.asset);

  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) async {
    _plan ??= RecordingPlanner.fromFixture(
      jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>,
    );
    return _plan!.plan(origin: origin, destination: destination, exit: exit);
  }
}
