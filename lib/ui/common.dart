// UI pieces shared across phases.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contract/app_state.dart';
import '../contract/providers.dart';
import 'ui_status.dart';
import 'map/framing.dart';
import 'map/obstacles.dart';
import 'theme/app_theme.dart';
import 'theme/sheet.dart';
import 'texts/texts.dart';
import 'theme/glyphs.dart';
import 'theme/look.dart';

/// Floating button to re-center the map when the user has moved it.
class RecenterButton extends ConsumerWidget {
  const RecenterButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.watch(controllerMapProvider);
    final c = BondiColors.of(context);
    return ListenableBuilder(
      listenable: ctl,
      builder:
          (context, _) => MapObstacle(
            active: ctl.free,
            // Hidden (shrunk to nothing) it is not there for a screen reader
            // or a finger either.
            child: ExcludeSemantics(
              excluding: !ctl.free,
              child: IgnorePointer(
                ignoring: !ctl.free,
                child: AnimatedScale(
                  scale: ctl.free ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: SheetButton(
                    key: const ValueKey('button-recenter'),
                    icon: Icons.my_location_rounded,
                    label: tx.recenterMap,
                    color: c.walk,
                    onTap: ctl.recenter,
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

/// On a trip, with a bus coming and out of sight: switches the camera between
/// following you and following the bus. Its label says what tapping it does ("See the bus" / "See me").
class TripCameraButton extends ConsumerWidget {
  const TripCameraButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(
      appStateProvider.select(
        (s) => switch (s.phase) {
          final TripPhase f => canSeeBus(f),
          _ => false,
        },
      ),
    );
    final showBus = ref.watch(showBusProvider);
    final map = ref.watch(controllerMapProvider);
    return ListenableBuilder(
      listenable: map,
      // "See the bus" only when it is not already in sight; "see me" (back
      // from following it) always.
      builder:
          (context, _) =>
              _build(context, ref, can && (showBus || !map.busInView), showBus),
    );
  }

  Widget _build(BuildContext context, WidgetRef ref, bool can, bool showBus) {
    final c = BondiColors.of(context);
    return CameraPill(
      id: 'button-camera',
      visible: can,
      icon:
          showBus
              ? Icons.person_pin_circle_rounded
              : Icons.directions_bus_rounded,
      iconColor: showBus ? c.walk : c.bus,
      text: showBus ? tx.seeMe : tx.seeTheBus,
      onTap: () {
        HapticFeedback.selectionClick();
        // The framing key changes: the map goes to the chosen one even if it
        // was moved by hand.
        ref.read(showBusProvider.notifier).state = !showBus;
      },
    );
  }
}

/// Among the options: switches the camera between the whole trip and the walk
/// to the first stop (where you are and the stop, close enough to see the
/// streets). Its label says what tapping it does.
class OptionsCameraButton extends ConsumerWidget {
  const OptionsCameraButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focused = ref.watch(optionFocusedProvider);
    final can = ref.watch(
      appStateProvider.select((s) {
        final f = s.phase;
        if (f is! OptionsPhase || f.options.isEmpty) return false;
        final o =
            f.options.where((o) => o.id == focused).firstOrNull ??
            f.options.where((o) => o.recommended).firstOrNull ??
            f.options.first;
        return accessWalk(o) != null;
      }),
    );
    final walk = ref.watch(seeWalkProvider);
    final c = BondiColors.of(context);
    return CameraPill(
      id: 'button-see-walk',
      visible: can,
      icon: walk ? Icons.route_rounded : Icons.directions_walk_rounded,
      iconColor: walk ? c.bus : c.walk,
      text: walk ? tx.seeWholeTrip : tx.seeTheWalk,
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(seeWalkProvider.notifier).state = !walk;
      },
    );
  }
}

/// A round pill over the map that moves the camera; shrinks away when it
/// cannot be used (and is then not there for a finger or a screen reader).
class CameraPill extends StatelessWidget {
  /// Key of the tappable part (and, with "-scale", of its scale).
  final String id;
  final bool visible;
  final IconData icon;
  final Color iconColor;
  final String text;
  final VoidCallback onTap;

  const CameraPill({
    super.key,
    required this.id,
    required this.visible,
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    return MapObstacle(
      active: visible,
      child: AnimatedScale(
        key: ValueKey('$id-scale'),
        scale: visible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: IgnorePointer(
          ignoring: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: Semantics(
              button: true,
              label: text,
              // The child's tap is excluded with its words: the action is
              // given here, or a screen reader could not press it.
              onTap: onTap,
              excludeSemantics: true,
              child: Pressable(
                child: Sheet(
                  padding: EdgeInsets.zero,
                  radio: rr(26),
                  elevated: false,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: ValueKey(id),
                      customBorder: const StadiumBorder(),
                      onTap: onTap,
                      child: SizedBox(
                        height: 52,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              BIcon(icon, size: 22, color: iconColor),
                              const SizedBox(width: 8),
                              Text(
                                look.caps(text),
                                semanticsLabel: text,
                                style: look.label(
                                  TextStyle(
                                    color: c.text,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visible name of a search point.
String pointName(SearchPoint? p, {String? empty}) => switch (p) {
  MyLocation() => tx.myLocation,
  ChosenPlace(:final place) => place.name,
  null => empty ?? tx.chooseAPlace,
};

/// Handle of the bottom sheets.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 36,
      height: 4,
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      decoration: BoxDecoration(
        color: BondiColors.of(context).textFaint.withValues(alpha: 0.5),
        borderRadius: rr(2),
      ),
    ),
  );
}

/// Reports its child's size every time it changes (after the frame).
class Measured extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onChange;
  const Measured({super.key, required this.onChange, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasured(onChange);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMeasured).onChange = onChange;
}

class _RenderMeasured extends RenderProxyBox {
  ValueChanged<Size> onChange;
  Size? _before;
  _RenderMeasured(this.onChange);

  @override
  void performLayout() {
    super.performLayout();
    if (size == _before) return;
    _before = size;
    final t = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(t));
  }
}

const _lowercase = {
  'a',
  'al',
  'de',
  'del',
  'el',
  'en',
  'la',
  'las',
  'los',
  'por',
  'y',
};

/// Turns "PLAZA INDEPENDENCIA" into "Plaza Independencia". Short acronyms
/// ("UAM", "CUTCSA") stay in uppercase; connectors go in lowercase.
String capitalize(String s) {
  final words = s.split(' ');
  return [
    for (var i = 0; i < words.length; i++)
      () {
        final p = words[i];
        if (p.isEmpty) return p;
        final drop = p.toLowerCase();
        if (i > 0 && _lowercase.contains(drop)) return drop;
        final acronym =
            p == p.toUpperCase() &&
            p.length <= 3 &&
            !_lowercase.contains(drop) &&
            RegExp(r'^[A-ZÁÉÍÓÚÑ]+$').hasMatch(p) &&
            !_abbreviations.contains(drop);
        if (acronym && words.length > 1) return p;
        return drop[0].toUpperCase() + drop.substring(1);
      }(),
  ].join(' ');
}

/// Street abbreviations that are not acronyms ("AV", "BV").
const _abbreviations = {'av', 'bv', 'dr', 'gral', 'pte', 'cno', 'ing', 'sta'};

/// The person asked for large text (system font size above ~130 %, up to
/// 200 % on Android 14). Lines that are cut short with "…" at normal size
/// wrap instead: a stop name or a button cut in half says nothing (WCAG 1.4.4).
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// [normal] lines at normal size; enough for any name with large text.
/// (Not null: with an ellipsis and no line limit, Flutter still cuts the
/// text at its first line.)
int linesFor(BuildContext context, int normal) =>
    largeText(context) ? 6 : normal;
