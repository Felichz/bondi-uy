// UI root: a persistent map with the current phase's panel on top.

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contract/app_state.dart';
import '../contract/edition.dart';
import '../contract/providers.dart';
import 'accessibility.dart';
import 'notices.dart';
import 'platform/storage.dart';
import 'search/search_screen.dart';
import 'demo/demo.dart';
import 'edition_choice.dart';
import 'ui_status.dart';
import 'explore/explore_panel.dart';
import 'map/framing.dart';
import 'map/obstacles.dart';
import 'map/scene.dart';
import 'map/bondi_map.dart';
import 'options/options_panel.dart';
import 'perf_probe.dart';
import 'settings.dart';
import 'texts/language_preference.dart';
import 'texts/texts.dart';
import 'theme/app_theme.dart';
import 'look_fade.dart';
import 'theme/look.dart';
import 'theme/sky.dart';
import 'theme/theme_preference.dart';
import 'trip/trip_panel.dart';
import 'web/web_frame.dart';

class BondiApp extends ConsumerWidget {
  const BondiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // On the web Flutter builds nothing for screen readers until someone
    // finds a hidden "Enable accessibility" button; the demo turns it on.
    if (kIsWeb) _webSemantics ??= SemanticsBinding.instance.ensureSemantics();
    final language = ref.watch(languageProvider);
    pinLanguage(language);
    // The style drawn ("Cielo" resolved to the hour's sky).
    final skin = ref.watch(resolvedSkinProvider);
    pinSkin(skin);
    // High contrast, the phone's or the app's: the inks go to 7:1.
    final contrast =
        ref.watch(a11yProvider.select((a) => a.highContrast)) ||
        (MediaQuery.maybeHighContrastOf(context) ?? false);
    pinContrast(contrast);
    final mode = ref.watch(resolvedModeProvider);
    // With "Cielo", each change of the sky through the day fades in over the
    // old one; a look the person picks is a cut.
    return LookFade(
      look: (skin, mode, contrast),
      choice: (
        ref.watch(skinProvider),
        ref.watch(preferenceThemeProvider),
        ref.watch(skinPreviewProvider),
        contrast,
      ),
      still:
          ref.watch(a11yProvider.select((a) => a.reduceMotion)) ||
          (MediaQuery.maybeDisableAnimationsOf(context) ?? false),
      child: MaterialApp(
        title: 'BondiUY',
        debugShowCheckedModeBanner: false,
        theme: themeBondi(Brightness.light, skin),
        darkTheme: themeBondi(Brightness.dark, skin),
        // A mouse drags to scroll too (on the web, Flutter only scrolls with
        // the wheel by default: the settings sheet and the options carousel
        // did not move when dragged).
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        // The person's light or dark; "Cielo"'s by the hour; the held one's.
        themeMode: mode,
        locale:
            language == Language.es
                ? const Locale('es', 'UY')
                : const Locale('en'),
        // Without these, Flutter's own words (what a screen reader says for a
        // sheet, a back button, a selected item) stayed in English.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('es', 'UY'), Locale('en')],
        // Changing language rebuilds everything with the new texts (the
        // logic and its state live outside, in the providers: nothing is lost).
        // A new style or contrast is only redrawn (_Restyle): the screen stays
        // the same, so the map keeps its markers and balloons where they are.
        // A new edition (demo or real app) is a new app: the screen starts over.
        home: HomeScreen(key: ValueKey((language, ref.watch(editionProvider)))),
        // On the web, on wide screens, inside a phone frame.
        builder: (context, child) {
          final forced = ref.watch(frameForcedProvider);
          // The app's accessibility settings, on top of the phone's (inside
          // the frame: they are the app's, not the page's around it).
          return WebFrame(
            force: forced != null,
            child: A11yScope(
              child: _Restyle(look: (skin, contrast), child: child!),
            ),
          );
        },
      ),
    );
  }
}

SemanticsHandle? _webSemantics;

/// Builds everything below again when [look] changes. The style and the
/// contrast are read from globals ([pinSkin], [pinContrast]) as well as from
/// the theme, so a widget that only reads the globals would not hear of the
/// change. Rebuilding keeps every widget's state: remounting the screen
/// instead made the map start over (the bus faded in again and its balloon
/// came back half a second later).
class _Restyle extends StatefulWidget {
  final Object look;
  final Widget child;
  const _Restyle({required this.look, required this.child});

  @override
  State<_Restyle> createState() => _RestyleState();
}

class _RestyleState extends State<_Restyle> {
  @override
  void didUpdateWidget(_Restyle old) {
    super.didUpdateWidget(old);
    if (old.look == widget.look) return;
    void dirty(Element e) {
      e.markNeedsBuild();
      e.visitChildren(dirty);
    }

    (context as Element).visitChildren(dirty);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // The screen may be rebuilt before this runs (the saved style or language
    // arrives and the app is rearmed): the new one starts it then.
    // While the person chooses between the demo and the real app nothing
    // starts (the real app would ask for the location): the choice mounts
    // a new screen, which starts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(editionChoosableProvider) &&
          ref.read(editionProvider) == null) {
        return;
      }
      ref.read(appActionsProvider).start();
    });
    // What the recommendation favors, as the person chose it last time.
    readPreference(preferenceKey).then((v) {
      final p = TripPreference.values.where((p) => p.name == v).firstOrNull;
      if (p != null && mounted) {
        ref.read(appActionsProvider).choosePreference(p);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(appStateProvider);
    final searching = ref.watch(searchOpenProvider);
    if (perfProbe) {
      perfLabel =
          searching != null ? 'search' : status.phase.runtimeType.toString();
    }
    final uiMap = MapUiStatus(
      optionFocused: ref.watch(optionFocusedProvider),
      showBus: ref.watch(showBusProvider),
      seeWalk: ref.watch(seeWalkProvider),
    );
    // Each new search shows the whole trip first.
    ref.listen<bool>(appStateProvider.select((s) => s.phase is OptionsPhase), (
      before,
      options,
    ) {
      if (!options) ref.read(seeWalkProvider.notifier).state = false;
    });
    // Each trip starts by following you.
    ref.listen<bool>(appStateProvider.select((s) => s.phase is TripPhase), (
      before,
      inTrip,
    ) {
      if (inTrip && before == false) {
        ref.read(showBusProvider.notifier).state = false;
      }
    });
    final c = BondiColors.of(context);
    final height = MediaQuery.sizeOf(context).height;
    final safe = MediaQuery.paddingOf(context);

    // Map areas covered by each phase's panels.
    final margins = switch (status.phase) {
      ExplorePhase() => EdgeInsets.only(
        top: safe.top + 84,
        bottom:
            status.stopQueried != null
                ? height * 0.45
                : status.demo != null
                ? safe.bottom + 12 + ref.watch(heightCardDemoProvider)
                : 24,
      ),
      OptionsPhase() => EdgeInsets.only(
        top: safe.top + 84,
        bottom: safe.bottom + 16 + ref.watch(heightSheetOptionsProvider),
      ),
      final TripPhase v => EdgeInsets.only(
        top: safe.top + 8 + ref.watch(heightCardTripProvider),
        bottom: v.status == TripStatus.completed ? height * 0.42 : 100,
      ),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (c.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              // For a screen reader the map is one picture with a name: what
              // it says is in the cards and the steps, which are read in
              // order (a canvas has no order). Its taps (a stop, closing a
              // stop) stay for the finger.
              child: Semantics(
                image: true,
                label: switch (status.phase) {
                  ExplorePhase() => tx.mapExplore,
                  _ => tx.mapTrip,
                },
                excludeSemantics: true,
                // Its own layer: the panels animating over it don't repaint
                // the map (and the film can capture the map alone).
                child: RepaintBoundary(
                  key: const ValueKey('map-layer'),
                  child: BondiMap(
                    key: const ValueKey('map'),
                    scene: buildScene(status, uiMap),
                    framing: framingOf(status, uiMap),
                    style: c.map,
                    margins: margins,
                    obstacles: ref.watch(mapObstaclesProvider),
                    controller: ref.watch(controllerMapProvider),
                    source: ref.watch(sourceTilesProvider),
                    decodeInIsolate: ref.watch(tilesInIsolateProvider),
                    onTapStop:
                        status.phase is ExplorePhase
                            ? ref.read(appActionsProvider).queryStop
                            : null,
                    onTapMap:
                        status.stopQueried != null
                            ? ref.read(appActionsProvider).closeStop
                            : null,
                    // Development (simulated mode): "I am here".
                    onLongPressMap:
                        status.canPlaceUser && status.phase is ExplorePhase
                            ? (place) {
                              HapticFeedback.selectionClick();
                              ref.read(appActionsProvider).placeUser(place);
                            }
                            : null,
                  ),
                ),
              ),
            ),
            // Under a sky style, the sky over the top of the map.
            const Positioned.fill(child: SkyBand()),
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder:
                    (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.03),
                          end: Offset.zero,
                        ).animate(a),
                        child: child,
                      ),
                    ),
                child: switch (status.phase) {
                  ExplorePhase() => const ExplorePanel(
                    key: ValueKey('phase-explore'),
                  ),
                  OptionsPhase() => const OptionsPanel(
                    key: ValueKey('phase-options'),
                  ),
                  TripPhase() => const TripPanel(key: ValueKey('phase-trip')),
                },
              ),
            ),
            if (searching != null)
              const Positioned.fill(
                child: SearchScreen(key: ValueKey('search')),
              ),
            // Dims the app under the ⚙ sheet (not while a style is held).
            const Positioned.fill(child: SettingsScrim()),
            const NoticeListener(),
            if (editionPending(ref))
              const Positioned.fill(child: EditionPrompt()),
          ],
        ),
      ),
    );
  }
}
