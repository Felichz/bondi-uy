// The trips recorded as videos: the same ones on the emulator
// (integration_test/trips_video_test.dart) and in the browser
// (lib/main_video.dart). Real OTP (the local server), the simulated world for
// the user and the buses, a Monday at 8:15, time sped up.

import '../contract/app_state.dart';
import '../logic/app_controller.dart';
import '../logic/ports.dart';
import '../logic/services/catalog_assets.dart';
import '../logic/services/otp.dart';
import '../logic/simulation/recording.dart';
import '../logic/simulation/simulated_world.dart';
import '../ui/texts/texts.dart';

class VideoTrip {
  final String name;
  final Coordinate origin;
  final Place destination;
  final String typed;

  /// Quick choice to take on the options screen, if any.
  final OptionEdge? choose;
  final Language language;
  final bool dark;
  const VideoTrip(
    this.name, {
    required this.origin,
    required this.destination,
    required this.typed,
    this.choose,
    this.language = Language.es,
    this.dark = false,
  });
}

const _malvin = Coordinate(-34.902448, -56.12828);

const _plaza = Place(
  id: 'plaza-independencia',
  name: 'Plaza Independencia',
  detail: 'Ciudad Vieja, Montevideo',
  coordinate: Coordinate(-34.906971, -56.19946),
);
const _engineering = Place(
  id: 'facultad-ingenieria',
  name: 'Facultad de Ingeniería',
  detail: 'Parque Rodó, Montevideo',
  coordinate: Coordinate(-34.9180, -56.1660),
);

const videoTrips = [
  // The D11 arrives first; the 104 walks about 370 m less.
  VideoTrip(
    'malvin-plaza',
    origin: _malvin,
    destination: _plaza,
    typed: 'plaza',
    choose: OptionEdge.lessWalking,
  ),
  // The direct 405 walks 1.3 km; 427 + 405 walks 260 m with a transfer.
  VideoTrip(
    'malvin-ingenieria',
    origin: _malvin,
    destination: _engineering,
    typed: 'ingenieria',
    choose: OptionEdge.lessWalking,
  ),
  // The direct 329 arrives ten minutes after 148 + 546.
  VideoTrip(
    'colon-clinicas',
    origin: Coordinate(-34.8040, -56.2240),
    destination: Place(
      id: 'hospital-clinicas',
      name: 'Hospital de Clínicas',
      detail: 'Parque Batlle, Montevideo',
      coordinate: Coordinate(-34.8836, -56.1666),
    ),
    typed: 'clinicas',
    choose: OptionEdge.fewerTransfers,
  ),
  // Across the city: arriving first takes three buses.
  VideoTrip(
    'cerro-trescruces',
    origin: Coordinate(-34.8858, -56.2593),
    destination: Place(
      id: 'tres-cruces',
      name: 'Terminal Tres Cruces',
      detail: 'Tres Cruces, Montevideo',
      coordinate: Coordinate(-34.8937, -56.1664),
    ),
    typed: 'tres cruces',
    choose: OptionEdge.arrivesFirst,
  ),
  // A short one with nothing to choose, in English and dark.
  VideoTrip(
    'pocitos-ingenieria-en',
    origin: Coordinate(-34.9125, -56.1500),
    destination: _engineering,
    typed: 'ingenieria',
    language: Language.en,
    dark: true,
  ),
];

/// Plans always for the same moment (Monday 8:18), so every run of a trip
/// offers the same options: the simulated clock runs fast, and the minute it
/// shows when the search happens depends on how long the device took.
class _PlanAt implements TripPlanner {
  final TripPlanner real;
  _PlanAt(this.real);

  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) => real.plan(
    origin: origin,
    destination: destination,
    exit: DateTime.utc(2026, 11, 30, 11, 18),
  );
}

/// The app's controller for [trip], planning against the OTP at [otpUrl]
/// with the world running [velocity] times faster than real time.
AppController videoController(
  VideoTrip trip, {
  required String otpUrl,
  required double velocity,
}) {
  final catalog = CatalogAssets();
  final world = SimulatedWorld(
    catalog: catalog,
    positionInitial: trip.origin,
    p: SimulationParams(velocity: velocity),
    // Monday 8:15 in Montevideo (UTC-3).
    nowSimulated: DateTime.utc(2026, 11, 30, 11, 15),
  );
  final plan = SimulatedPlanner(_PlanAt(PlannerOtp(url: otpUrl)), world);
  return AppController(
    planner: plan,
    arrivals: SimulatedArrivals(world),
    places: FixedPlaces([
      for (final p in FixedPlaces.montevideo.places)
        if (p.id != trip.destination.id) p,
      trip.destination,
    ]),
    catalog: catalog,
    location: SimulatedLocation(world),
    clock: world.now,
    config: LogicConfig(
      pollBus: Duration(milliseconds: (10000 / velocity).round()),
    ),
    onStartTrip: (o) => world.traverse(o, plan.shapesOf(o.id)),
    onFinishTrip: world.stop,
  );
}
