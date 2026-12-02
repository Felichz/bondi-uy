// Five trips driven on a real device, to be screen-recorded (see
// scripts/record_trip_videos.ps1). Real OTP (the local server, seen from the
// emulator at 10.0.2.2), the simulated world for the user and the buses, a
// Monday at 8:15, time sped up.
//
//   flutter test integration_test/trips_video_test.dart -d emulator-5554 --dart-define=VIDEO_TRIP=1
//
// Each trip searches its destination as a person would, looks at the
// options, takes a quick choice when the trip calls for one, and rides to
// the end.

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/contract/providers.dart';
import 'package:bondi_uy/logic/app_controller.dart';
import 'package:bondi_uy/ui/app.dart';
import 'package:bondi_uy/ui/texts/language_preference.dart';
import 'package:bondi_uy/ui/theme/theme_preference.dart';
import 'package:bondi_uy/video/video_trips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

final _controller = StateNotifierProvider<AppController, AppState>(
  (ref) => throw UnimplementedError(),
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const which = int.fromEnvironment('VIDEO_TRIP', defaultValue: 1);
  final velocity =
      const int.fromEnvironment('VIDEO_SPEED', defaultValue: 15).toDouble();
  final trip = videoTrips[which - 1];

  testWidgets('trip ${trip.name}', (tester) async {
    Future<void> idle(Duration d) async {
      final end = DateTime.now().add(d);
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 16));
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
    }

    Future<void> until(
      bool Function() ok,
      String what, {
      int seconds = 60,
    }) async {
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (!ok()) {
        if (DateTime.now().isAfter(end)) fail('not in time: $what');
        await idle(const Duration(milliseconds: 200));
      }
    }

    Future<void> tap(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await idle(const Duration(milliseconds: 500));
    }

    final controller = videoController(
      trip,
      otpUrl: 'http://10.0.2.2:8080/otp/routers/default/index/graphql',
      velocity: velocity,
    );
    final container = ProviderContainer(
      overrides: [
        appStateProvider.overrideWith((ref) => ref.watch(_controller)),
        appActionsProvider.overrideWith(
          (ref) => ref.watch(_controller.notifier),
        ),
        _controller.overrideWith((ref) => controller),
        languageProvider.overrideWith(
          (_) => LanguagePreference(initial: trip.language, persist: false),
        ),
        preferenceThemeProvider.overrideWith(
          (_) =>
              ThemePreference(persist: false)
                ..pin(trip.dark ? ThemeMode.dark : ThemeMode.light),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const BondiApp()),
    );
    // The recording script cuts the video to start here.
    debugPrint('VIDEO ready');
    // The map loads around the user.
    await idle(const Duration(seconds: 4));

    // Search the destination, as a person would.
    await tap('search-destination');
    await tester.enterText(
      find.byKey(const ValueKey('field-destination')),
      trip.typed,
    );
    await idle(const Duration(milliseconds: 1500));
    await tap('suggestion-${trip.destination.id}');
    await until(
      () => find.byKey(const ValueKey('start-trip')).evaluate().isNotEmpty,
      'options',
    );
    // A moment to read the options.
    await idle(const Duration(seconds: 5));

    final options = (controller.state.phase as OptionsPhase).options;
    debugPrint(
      'VIDEO options: ${[for (final o in options) '${o.lines.join('+')} ${o.transfers}T ${o.walkMeters}m ${o.edges.map((e) => e.name)}${o.recommended ? ' *' : ''}'].join(' | ')}',
    );
    // Swipe through every option and back, so each card's facts and their
    // differences against the recommended one can be read.
    final carousel = find.byKey(const ValueKey('options-carousel'));
    for (var i = 1; i < options.length; i++) {
      await tester.fling(carousel, const Offset(-300, 0), 800);
      await idle(const Duration(milliseconds: 3500));
    }
    for (var i = 1; i < options.length; i++) {
      await tester.fling(carousel, const Offset(300, 0), 800);
      await idle(const Duration(milliseconds: 1200));
    }
    // The ranking decides which choices a trip offers; take this one if it
    // is there.
    final chip = find.byKey(ValueKey('choice-${trip.choose?.name}'));
    if (trip.choose != null && chip.evaluate().isNotEmpty) {
      await tester.tap(chip);
      await idle(const Duration(seconds: 3));
    }

    await tap('start-trip');
    await until(
      () {
        final f = controller.state.phase;
        return f is TripPhase && f.status == TripStatus.completed;
      },
      'the trip ends',
      seconds: 600,
    );
    await idle(const Duration(seconds: 5));
    await tap('trip-done');
    await idle(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox.shrink());
    await idle(const Duration(seconds: 1));
    // The recording script cuts the video here.
    debugPrint('VIDEO end');
    await idle(const Duration(seconds: 1));
    // Unmount first, then let go of the state, as the app itself does.
    await tester.pumpWidget(const SizedBox.shrink());
    await idle(const Duration(seconds: 1));
    container.dispose();
  });
}
