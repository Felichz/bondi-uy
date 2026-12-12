// Harness to run the full app in widget tests (headless):
// - real pixel map with recorded tiles (test/fixtures/teselas)
// - real logic (AppController) with a recorded OTP plan and a simulated world
// - real fonts loaded so the screenshots are readable
// - fake time controlled by the test

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bondi_uy/ui/accessibility.dart';
import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/contract/edition.dart';
import 'package:bondi_uy/contract/providers.dart';
import 'package:bondi_uy/contract/traces.dart';
import 'package:bondi_uy/logic/app_controller.dart';
import 'package:bondi_uy/logic/traced.dart';
import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/catalog_assets.dart';
import 'package:bondi_uy/logic/simulation/demo.dart';
import 'package:bondi_uy/logic/simulation/recording.dart';
import 'package:bondi_uy/logic/simulation/simulated_world.dart';
import 'package:bondi_uy/ui/app.dart';
import 'package:bondi_uy/ui/ui_status.dart';
import 'package:bondi_uy/ui/theme/theme_preference.dart';
import 'package:bondi_uy/ui/texts/language_preference.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:bondi_uy/ui/map/tiles/tile_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/theme/sky.dart';

import '../logic/fixture.dart';

const originFixture = Coordinate(-34.902448, -56.12828);

/// Tiles preloaded in memory (fake time does not wait for real I/O).
class MemoryTiles implements TileSource {
  final Map<String, Uint8List> _data;
  MemoryTiles(this._data);

  static MemoryTiles? _cache;
  static MemoryTiles load() =>
      _cache ??= () {
        final data = <String, Uint8List>{};
        for (final f in Directory(
          'test/fixtures/teselas',
        ).listSync(recursive: true)) {
          if (f is! File || !f.path.endsWith('.pbf')) continue;
          final parts = f.uri.pathSegments;
          final n = parts.length;
          data['${parts[n - 3]}/${parts[n - 2]}/${parts[n - 1].split('.').first}'] =
              f.readAsBytesSync();
        }
        return MemoryTiles(data);
      }();

  @override
  Future<Uint8List?> bytes(int z, int x, int y) async => _data['$z/$x/$y'];
}

/// Bundle that reads assets from the project's disk.
class DiskBundle extends CachingAssetBundle {
  final Map<String, ByteData> _cache = {};
  @override
  Future<ByteData> load(String key) async =>
      _cache[key] ??= ByteData.sublistView(File(key).readAsBytesSync());

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      utf8.decode(File(key).readAsBytesSync());
}

bool _sourcesLoaded = false;

Future<void> loadSources() async {
  if (_sourcesLoaded) return;
  _sourcesLoaded = true;
  // The fonts ship with the Flutter SDK running the tests: next to the
  // flutter_tester binary (bin/cache/artifacts/engine/<platform>/), or under
  // FLUTTER_ROOT. The sibling SDK checkout is the old fallback. File names
  // are matched ignoring case: the SDK ships `Roboto-Regular.ttf`, and
  // Linux file systems are case-sensitive.
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
  final dir = [
        '${artifacts.path}/material_fonts',
        if (Platform.environment['FLUTTER_ROOT'] case final root?)
          '$root/bin/cache/artifacts/material_fonts',
        '../bondi-uy-flutter/flutter/bin/cache/artifacts/material_fonts',
      ]
      .map(Directory.new)
      .firstWhere(
        (d) => d.existsSync(),
        orElse:
            () =>
                throw StateError(
                  'Material fonts not found (looked next to ${Platform.resolvedExecutable})',
                ),
      );
  final files = {
    for (final f in dir.listSync().whereType<File>())
      f.uri.pathSegments.last.toLowerCase(): f,
  };
  ByteData font(String name) {
    final file = files[name];
    if (file == null) throw StateError('Font $name not found in ${dir.path}');
    return ByteData.sublistView(file.readAsBytesSync());
  }

  final roboto = FontLoader('Roboto');
  for (final f in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ]) {
    roboto.addFont(Future.value(font(f)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons');
  icons.addFont(Future.value(font('materialicons-regular.otf')));
  await icons.load();
  // The Boleto style's letters (assets/fonts), so its screenshots read.
  for (final (family, files) in [
    ('Barlow', ['Regular', 'Medium', 'SemiBold']),
    ('Barlow Condensed', ['Medium', 'SemiBold', 'Bold']),
    ('IBM Plex Mono', ['Medium', 'SemiBold']),
  ]) {
    final loader = FontLoader(family);
    final stem = family.replaceAll(' ', '');
    for (final w in files) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/$stem-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
  }
  // The skies' title letters (one file each).
  for (final (family, file) in [
    ('Fraunces', 'Fraunces'),
    ('Newsreader', 'Newsreader'),
    ('Bricolage Grotesque', 'BricolageGrotesque'),
    ('DM Serif Display', 'DMSerifDisplay-Regular'),
    ('Young Serif', 'YoungSerif-Regular'),
  ]) {
    final loader = FontLoader(family)..addFont(
      Future.value(
        ByteData.sublistView(File('assets/fonts/$file.ttf').readAsBytesSync()),
      ),
    );
    await loader.load();
  }
}

class Harness {
  final WidgetTester tester;
  final SimulatedWorld world;
  final AppController controller;
  final ProviderContainer container;

  /// Calls between parts (only when the web presentation wraps the app).
  AnnotatedTraces? traces;
  bool get frame => traces != null;
  Duration _elapsed = Duration.zero;
  int _capture = 0;
  final String prefix;

  Harness._(
    this.tester,
    this.world,
    this.controller,
    this.container,
    this.prefix,
  );

  static Future<Harness> mount(
    WidgetTester tester, {
    String prefix = 'flow',
    double velocity = 10,
    Size size = const Size(412, 892),
    TripPlanner Function(TripPlanner real)? wrapPlan,
    LocationSource Function(LocationSource real)? wrapLocation,
    bool withoutAnimations = false,
    bool dark = false,
    Skin skin = Skin.rambla,
    bool demo = false,
    Language language = Language.es,
    // Where the user is, for plans that do not start at [originFixture].
    Coordinate? origin,
    // The web presentation around it (true: the "inside" view), with the
    // calls between parts reported.
    bool? frame,
    // The app's accessibility settings (Settings, Accessibility).
    A11ySettings a11y = A11ySettings.standard,
    // The real build, before the person chose between the demo and the real
    // app: the question is on screen and each answer builds its controller.
    bool choosingEdition = false,
  }) async {
    await loadSources();
    if (withoutAnimations) {
      // As on the emulator/phones with "Remove animations" enabled.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    // A phone at the density of a real one; the web presentation at the
    // density of a desktop screen.
    final density = frame == null ? 2.625 : 1.0;
    tester.view.physicalSize = size * density;
    tester.view.devicePixelRatio = density;
    late Harness harness;
    final catalog = CatalogAssets(bundle: DiskBundle());
    final traces = frame == null ? null : AnnotatedTraces();
    final world = SimulatedWorld(
      catalog: catalog,
      positionInitial:
          demo || choosingEdition ? houseDemo : origin ?? originFixture,
      p: SimulationParams(velocity: velocity, waitMin: 60),
      nowSimulated: DateTime(2026, 9, 28, 18),
      elapsed: () => harness._elapsed,
    );
    final base = RecordingPlanner.fromFixture(fixture());
    final plan = SimulatedPlanner(wrapPlan?.call(base) ?? base, world);
    final location = SimulatedLocation(world);
    AppController make(bool demo) =>
        demo
            ? createControllerDemo(
              world: world,
              catalog: catalog,
              bundle: DiskBundle(),
              traces: traces,
              config: const LogicConfig(pollBus: Duration(milliseconds: 1500)),
            )
            : AppController(
              planner: plan,
              arrivals: SimulatedArrivals(world),
              places: FixedPlaces.montevideo,
              catalog: catalog,
              location: wrapLocation?.call(location) ?? location,
              clock: world.now,
              config: LogicConfig(
                pollBus: Duration(milliseconds: (10000 / velocity).round()),
              ),
              onStartTrip: (o) => world.traverse(o, plan.shapesOf(o.id)),
              onConfirmStep: world.confirmStep,
              onFinishTrip: world.stop,
            );
    final controller = make(demo);
    final container = ProviderContainer(
      overrides: [
        appStateProvider.overrideWith((ref) => ref.watch(_controllerProvider)),
        appActionsProvider.overrideWith((ref) {
          final actions = ref.watch(_controllerProvider.notifier);
          return traces == null ? actions : TracedActions(actions, traces);
        }),
        tracesProvider.overrideWithValue(traces),
        frameForcedProvider.overrideWithValue(frame),
        if (choosingEdition) ...[
          editionChoosableProvider.overrideWithValue(true),
          _controllerProvider.overrideWith(
            (ref) => make(ref.watch(editionProvider) == Edition.demo),
          ),
        ] else
          _controllerProvider.overrideWith((ref) => controller),
        sourceTilesProvider.overrideWithValue(MemoryTiles.load()),
        tilesInIsolateProvider.overrideWithValue(false),
        languageProvider.overrideWith(
          (_) => LanguagePreference(initial: language, persist: false),
        ),
        // "Cielo" follows the simulated clock.
        skyClockProvider.overrideWithValue(world.now),
        skyTickProvider.overrideWith((_) => const Stream.empty()),
        a11yProvider.overrideWith(
          (_) => A11yPreference(initial: a11y, persist: false),
        ),
        skinProvider.overrideWith(
          (_) => SkinPreference(persist: false)..pin(skin),
        ),
        preferenceThemeProvider.overrideWith(
          (_) =>
              ThemePreference(persist: false)
                ..pin(dark ? ThemeMode.dark : ThemeMode.light),
        ),
      ],
    );
    harness = Harness._(tester, world, controller, container, prefix)
      ..traces = traces;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(key: _root, child: const BondiApp()),
      ),
    );
    await harness.wait(const Duration(milliseconds: 600));
    return harness;
  }

  /// Advances real (and simulated) time in steps, pumping frames.
  Future<void> wait(
    Duration d, {
    Duration step = const Duration(milliseconds: 100),
  }) async {
    var rest = d;
    while (rest > Duration.zero) {
      final p = rest < step ? rest : step;
      _elapsed += p;
      await tester.pump(p);
      rest -= p;
    }
  }

  /// Advances until [condicion] holds (or fails after [maximo]).
  Future<void> until(
    bool Function() condition, {
    Duration max = const Duration(minutes: 5),
    Duration step = const Duration(milliseconds: 250),
    String? reason,
  }) async {
    var t = Duration.zero;
    while (!condition()) {
      if (t > max) {
        fail('Not met in time: ${reason ?? ''}');
      }
      await wait(step, step: step);
      t += step;
    }
  }

  /// Current phase (shortcut for asserts).
  Phase get phase => controller.state.phase;

  Future<void> tap(String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await wait(const Duration(milliseconds: 400));
  }

  /// Searches for "plaza" and picks Plaza Independencia; waits for the options.
  Future<void> searchSquare() async {
    await tap('search-destination');
    await tester.enterText(
      find.byKey(const ValueKey('field-destination')),
      'plaza',
    );
    await wait(const Duration(milliseconds: 600));
    await tap('suggestion-plaza-independencia');
    await until(
      () =>
          phase is OptionsPhase &&
          (phase as OptionsPhase).status != OptionsStatus.loading,
      reason: 'options computed',
    );
    await wait(const Duration(milliseconds: 500));
  }

  /// Advances until the trip reaches step [paso] (or completes).
  Future<void> untilStep(
    int step, {
    Duration max = const Duration(minutes: 6),
  }) => until(
    () {
      final f = phase;
      return f is TripPhase &&
          (f.currentStep >= step || f.status == TripStatus.completed);
    },
    max: max,
    step: const Duration(milliseconds: 500),
    reason: 'reach step $step',
  );

  /// Saves a PNG screenshot of the screen to build/capturas/.
  ///
  /// [path] and [pixelRatio] are for the film frames (film/capture_test.dart).
  Future<void> capture(String name, {String? path, double? pixelRatio}) async {
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_root),
    );
    await tester.runAsync(() async {
      // A phone, sharper; the desktop presentation, at real size.
      final img = await boundary.toImage(
        pixelRatio: pixelRatio ?? (frame ? 1.0 : 1.5),
      );
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final f = File(
        path ??
            'build/capturas/${prefix}_${(++_capture).toString().padLeft(2, '0')}_$name.png',
      );
      await f.parent.create(recursive: true);
      await f.writeAsBytes(png!.buffer.asUint8List());
    });
  }

  /// Unmounts the app (cancels timers) and releases the container.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    container.dispose();
  }
}

/// Traces that also note which parts were called (without subscribing: a
/// subscription from the test blocks unmounting under fake time).
class AnnotatedTraces extends Traces {
  final calls = <(Piece, Piece)>{};

  @override
  void emit(Piece from, Piece toward, String call, {String? result}) {
    calls.add((from, toward));
    super.emit(from, toward, call, result: result);
  }
}

final _root = GlobalKey();
final _controllerProvider = StateNotifierProvider<AppController, AppState>(
  (ref) => throw UnimplementedError(),
);
