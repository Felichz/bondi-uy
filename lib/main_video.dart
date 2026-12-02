// The video trips played by themselves in the browser, to be recorded
// (scripts/record_web_videos.mjs). The app is the real one; an autopilot
// touches it as a person would: real taps and swipes on the screen, the same
// steps as integration_test/trips_video_test.dart.
//
//   flutter build web -t lib/main_video.dart
//   open index.html?marco=0&viaje=3   (optionally &otp=<graphql url>&speed=15)
//
// It prints "VIDEO ready" / "VIDEO end" on the console so the recorder can cut.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'contract/app_state.dart';
import 'contract/providers.dart';
import 'logic/app_controller.dart';
import 'ui/app.dart';
import 'ui/texts/language_preference.dart';
import 'ui/theme/look.dart';
import 'ui/theme/theme_preference.dart';
import 'video/video_trips.dart';

final _controller = StateNotifierProvider<AppController, AppState>(
  (ref) => throw UnimplementedError(),
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final q = Uri.base.queryParameters;
  final which = int.tryParse(q['viaje'] ?? '') ?? 1;
  final trip = videoTrips[(which - 1).clamp(0, videoTrips.length - 1)];
  final controller = videoController(
    trip,
    otpUrl:
        q['otp'] ?? 'http://localhost:8080/otp/routers/default/index/graphql',
    velocity: double.tryParse(q['speed'] ?? '') ?? 15,
  );
  runApp(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => ref.watch(_controller)),
        appActionsProvider.overrideWith(
          (ref) => ref.watch(_controller.notifier),
        ),
        _controller.overrideWith((ref) => controller),
        languageProvider.overrideWith(
          (_) => LanguagePreference(initial: trip.language, persist: false),
        ),
        // ?estilo=boleto
        skinProvider.overrideWith(
          (_) => SkinPreference(persist: false)..pin(
            Skin.values.where((s) => s.name == q['estilo']).firstOrNull ??
                Skin.rambla,
          ),
        ),
        preferenceThemeProvider.overrideWith(
          (_) =>
              ThemePreference(persist: false)
                ..pin(trip.dark ? ThemeMode.dark : ThemeMode.light),
        ),
      ],
      child: const BondiApp(),
    ),
  );
  unawaited(_autopilot(trip, controller));
}

Future<void> _autopilot(VideoTrip trip, AppController controller) async {
  late AppState state;
  controller.addListener((s) => state = s);
  final r = _Robot();
  // Wait for the first frame and a few seconds for the map to load.
  await r.until(() => r.find('search-destination') != null, 'home');
  debugPrint('VIDEO ready');
  await r.idle(4000);

  // Search the destination, as a person would.
  await r.tap('search-destination');
  await r.until(() => r.find('field-destination') != null, 'search');
  await r.type('field-destination', trip.typed);
  await r.idle(1500);
  await r.until(
    () => r.find('suggestion-${trip.destination.id}') != null,
    'suggestion',
  );
  await r.tap('suggestion-${trip.destination.id}');
  await r.until(() => r.find('start-trip') != null, 'options', seconds: 60);
  // A moment to read the options.
  await r.idle(5000);

  final options = (state.phase as OptionsPhase).options;
  // Swipe through every option and back, so each card's facts and their
  // differences against the recommended one can be read.
  for (var i = 1; i < options.length; i++) {
    await r.fling('options-carousel', -300);
    await r.idle(3500);
  }
  for (var i = 1; i < options.length; i++) {
    await r.fling('options-carousel', 300);
    await r.idle(1200);
  }
  if (trip.choose != null && r.find('choice-${trip.choose!.name}') != null) {
    await r.tap('choice-${trip.choose!.name}');
    await r.idle(3000);
  }

  await r.tap('start-trip');
  await r.until(
    () {
      final f = state.phase;
      return f is TripPhase && f.status == TripStatus.completed;
    },
    'the trip ends',
    seconds: 900,
  );
  await r.idle(5000);
  if (r.find('trip-done') != null) await r.tap('trip-done');
  await r.idle(3000);
  debugPrint('VIDEO end');
}

/// Touches the running app through the same pointer events a finger makes.
class _Robot {
  var _pointer = 900;
  final _clock = Stopwatch()..start();

  Future<void> idle(int ms) => Future.delayed(Duration(milliseconds: ms));

  Future<void> until(
    bool Function() ok,
    String what, {
    int seconds = 30,
  }) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (!ok()) {
      if (DateTime.now().isAfter(end)) {
        debugPrint('VIDEO failed: not in time: $what');
        throw StateError('not in time: $what');
      }
      await idle(200);
    }
  }

  /// The element with key [key] that is on screen, if any.
  Element? find(String key) {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget.key == ValueKey(key)) {
        final box = e.renderObject;
        if (box is RenderBox && box.attached && box.hasSize) {
          found = e;
          return;
        }
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return found;
  }

  Offset _center(String key) {
    final e = find(key);
    if (e == null) throw StateError('not on screen: $key');
    final box = e.renderObject! as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  Duration get _now => _clock.elapsed;

  void _send(PointerEvent e) => GestureBinding.instance.handlePointerEvent(e);

  Future<void> tap(String key) async {
    final p = _center(key);
    final id = _pointer++;
    _send(
      PointerDownEvent(
        pointer: id,
        position: p,
        kind: PointerDeviceKind.touch,
        timeStamp: _now,
      ),
    );
    await idle(90);
    _send(
      PointerUpEvent(
        pointer: id,
        position: p,
        kind: PointerDeviceKind.touch,
        timeStamp: _now,
      ),
    );
    await idle(500);
  }

  /// A quick horizontal swipe of [dx] px across the middle of [key].
  Future<void> fling(String key, double dx) async {
    final start = _center(key);
    final id = _pointer++;
    _send(
      PointerDownEvent(
        pointer: id,
        position: start,
        kind: PointerDeviceKind.touch,
        timeStamp: _now,
      ),
    );
    const steps = 10;
    var last = start;
    for (var i = 1; i <= steps; i++) {
      await idle(16);
      final p = start + Offset(dx * i / steps, 0);
      _send(
        PointerMoveEvent(
          pointer: id,
          position: p,
          delta: p - last,
          kind: PointerDeviceKind.touch,
          timeStamp: _now,
        ),
      );
      last = p;
    }
    _send(
      PointerUpEvent(
        pointer: id,
        position: last,
        kind: PointerDeviceKind.touch,
        timeStamp: _now,
      ),
    );
  }

  /// Types [text] into the field [key], as the keyboard would.
  Future<void> type(String key, String text) async {
    final field = find(key)!;
    EditableTextState? state;
    void visit(Element e) {
      if (state != null) return;
      if (e is StatefulElement && e.state is EditableTextState) {
        state = e.state as EditableTextState;
        return;
      }
      e.visitChildren(visit);
    }

    visit(field);
    final s = state!;
    s.requestKeyboard();
    // One letter at a time, so it reads as typing in the video.
    for (var i = 1; i <= text.length; i++) {
      s.userUpdateTextEditingValue(
        TextEditingValue(
          text: text.substring(0, i),
          selection: TextSelection.collapsed(offset: i),
        ),
        SelectionChangedCause.keyboard,
      );
      await idle(110);
    }
  }
}
