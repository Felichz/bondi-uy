// Trip phase: one clear instruction per step, which advances on its own.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contract/app_state.dart';
import '../../contract/providers.dart';
import '../common.dart';
import '../ui_status.dart';
import '../map/obstacles.dart';
import '../formats.dart';
import '../spoken.dart';
import '../theme/badges.dart';
import '../theme/app_theme.dart';
import '../theme/sheet.dart';
import 'itinerary.dart';
import '../texts/texts.dart';
import '../theme/glyphs.dart';
import '../theme/look.dart';

class TripPanel extends ConsumerStatefulWidget {
  const TripPanel({super.key});

  @override
  ConsumerState<TripPanel> createState() => _TripPanelState();
}

class _TripPanelState extends ConsumerState<TripPanel> {
  /// Brief confirmation of a step advance ("Subiste al D1").
  ({int id, String text, IconData icon})? _advance;
  Timer? _hideAdvance;
  int _ids = 0;

  @override
  void dispose() {
    _hideAdvance?.cancel();
    super.dispose();
  }

  void _onPhaseChange(Phase? before, Phase now) {
    if (before is! TripPhase || now is! TripPhase) return;
    final advanced =
        now.currentStep > before.currentStep ||
        (now.status == TripStatus.completed &&
            before.status != TripStatus.completed);
    // A notice from the previous step ("¡Bajate en la próxima!", "Tu bus está
    // llegando") no longer applies: it goes away and does not cover what comes next.
    if (advanced) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    if (now.status == TripStatus.completed &&
        before.status != TripStatus.completed) {
      HapticFeedback.heavyImpact();
      return;
    }
    if (now.currentStep <= before.currentStep) return;
    final (text, icon) = switch (before.currentLeg) {
      WalkLeg() => (tx.arrivedToStop, Icons.hail_rounded),
      WaitLeg(:final line) => (
        tx.boardedOn(line),
        Icons.directions_bus_rounded,
      ),
      BusLeg(:final line) => (
        tx.gotOffLine(line),
        Icons.directions_walk_rounded,
      ),
    };
    HapticFeedback.mediumImpact();
    _hideAdvance?.cancel();
    setState(() => _advance = (id: ++_ids, text: text, icon: icon));
    _hideAdvance = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _advance = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Phase>(appStateProvider.select((s) => s.phase), _onPhaseChange);
    final status = ref.watch(appStateProvider);
    final phase = status.phase;
    if (phase is! TripPhase) return const SizedBox.shrink();
    final destination = pointName(
      status.search.destination,
      empty: tx.yourDestination,
    );
    final completed = phase.status == TripStatus.completed;
    final advance = _advance;
    return SafeArea(
      child: Stack(
        children: [
          if (!completed)
            Positioned(
              left: 12,
              right: 12,
              top: 8,
              child: Measured(
                onChange:
                    (t) =>
                        ref.read(heightCardTripProvider.notifier).state =
                            t.height,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  layoutBuilder:
                      (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, if (current != null) current],
                      ),
                  transitionBuilder:
                      (c, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0.04, 0),
                            end: Offset.zero,
                          ).animate(a),
                          child: c,
                        ),
                      ),
                  child: _CardStep(
                    phase,
                    destination,
                    key: ValueKey('step-${phase.currentStep}'),
                  ),
                ),
              ),
            ),
          if (!completed)
            // Above the step advance confirmation ("Subiste al D1").
            const Positioned(
              right: 16,
              bottom: 136,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TripCameraButton(),
                  SizedBox(height: 12),
                  RecenterButton(),
                ],
              ),
            ),
          if (!completed)
            Positioned(
              left: 12,
              right: 12,
              bottom: 78,
              // The map keeps clear of the whole notice from its first frame,
              // not of what it covers while it grows in (that lags a frame
              // behind and lets a balloon slip under it).
              child: Center(
                child: MapObstacle(
                  active: advance != null,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutBack,
                    transitionBuilder:
                        (c, a) => FadeTransition(
                          opacity: a,
                          child: ScaleTransition(scale: a, child: c),
                        ),
                    child:
                        advance == null
                            ? const SizedBox.shrink()
                            : _AdvancePill(
                              advance.text,
                              advance.icon,
                              key: ValueKey('advance-${advance.id}'),
                            ),
                  ),
                ),
              ),
            ),
          if (!completed)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: _BottomBar(phase, destination),
            ),
          if (completed)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: _Arrival(phase, destination),
            ),
        ],
      ),
    );
  }
}

/// "✓ Subiste al D1": confirms that the trip advanced on its own.
class _AdvancePill extends StatelessWidget {
  final String text;
  final IconData icon;
  const _AdvancePill(this.text, this.icon, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    // Said with the new step's heading (_lead), not twice.
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 7, 16, 7),
        decoration: BoxDecoration(
          color: c.action,
          borderRadius: rr(24),
          boxShadow: [
            BoxShadow(
              color: c.shadow,
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: c.live, shape: BoxShape.circle),
              child: BIcon(
                Icons.check_rounded,
                size: 18,
                color: BondiColors.onFill(c.live),
              ),
            ),
            const SizedBox(width: 10),
            BIcon(icon, size: 18, color: c.overAction.withValues(alpha: 0.7)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                key: const ValueKey('trip-advance'),
                style: TextStyle(
                  color: c.overAction,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Instruction card
// ---------------------------------------------------------------------------

class _CardStep extends StatelessWidget {
  final TripPhase f;
  final String destination;
  const _CardStep(this.f, this.destination, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = f.currentLeg;
    final urgent = t is BusLeg && f.progress.stopsLeft == 0;
    return _Highlight(
      active: urgent,
      child: Sheet(
        key: const ValueKey('trip-card'),
        radio: rr(28),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(f),
            const SizedBox(height: 10),
            _StripSteps(f),
            // Boleto: the stub with the steps tears off from the instruction.
            if (look.printed)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Perforation(),
              )
            else
              const SizedBox(height: 16),
            switch (t) {
              WalkLeg() => _StepWalk(f, t, destination),
              WaitLeg() => _StepWait(f, t),
              BusLeg() => _StepBus(f, t),
            },
          ],
        ),
      ),
    );
  }
}

/// Border that pulses around the card: "bajate en la próxima".
class _Highlight extends StatefulWidget {
  final bool active;
  final Widget child;
  const _Highlight({required this.active, required this.child});

  @override
  State<_Highlight> createState() => _HighlightState();
}

class _HighlightState extends State<_Highlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _synchronize();
  }

  @override
  void didUpdateWidget(_Highlight old) {
    super.didUpdateWidget(old);
    _synchronize();
  }

  void _synchronize() {
    final beat = widget.active && !MediaQuery.disableAnimationsOf(context);
    if (beat && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!beat && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    final c = BondiColors.of(context);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder:
          (context, child) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: rr(28),
              border: Border.all(
                color: c.bus.withValues(
                  alpha: _c.isAnimating ? 0.45 + 0.55 * _c.value : 1,
                ),
                width: 3,
              ),
            ),
            child: child,
          ),
    );
  }
}

class _Header extends StatelessWidget {
  final TripPhase f;
  const _Header(this.f);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final style = look.label(
      TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: c.textSoft,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Row(
      children: [
        // Said with the instruction (the card's heading), not apart.
        ExcludeSemantics(
          child: Text(
            look.caps(tx.stepNofM(f.currentStep + 1, f.totalSteps)),
            semanticsLabel: tx.stepNofM(f.currentStep + 1, f.totalSteps),
            key: const ValueKey('trip-step'),
            style: style,
          ),
        ),
        const Spacer(),
        BIcon(Icons.flag_rounded, size: 15, color: c.textSoft),
        const SizedBox(width: 4),
        Text(
          look.caps(tx.arrive(time(f.option.arrival))),
          semanticsLabel: tx.arrive(time(f.option.arrival)),
          key: const ValueKey('trip-arrive'),
          style: style,
        ),
      ],
    );
  }
}

class _StripSteps extends StatelessWidget {
  final TripPhase f;
  const _StripSteps(this.f);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    Color color(Leg t) => switch (t) {
      WalkLeg() => c.walk,
      WaitLeg() => c.live,
      BusLeg() => c.bus,
    };
    final fraction = f.progress.fraction;
    // Drawn progress; the words say it (the step, the meters, the stops).
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < f.totalSteps; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              flex: f.option.legs[i] is BusLeg ? 3 : 2,
              child: ClipRRect(
                borderRadius: rr(3),
                child: SizedBox(
                  height: 5,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color:
                            i < f.currentStep
                                ? c.text.withValues(alpha: 0.55)
                                : i == f.currentStep
                                ? color(
                                  f.option.legs[i],
                                ).withValues(alpha: 0.25)
                                : c.separator,
                      ),
                      // The current step fills with its progress.
                      if (i == f.currentStep)
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor:
                              fraction == null ? 1 : math.max(0.12, fraction),
                          child: ColoredBox(color: color(f.option.legs[i])),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What a screen reader says first on a step, and again whenever it
/// changes: what just happened (the previous step done, as the green pill
/// shows it), the step, and the instruction. The card's heading, and a live
/// region: a new step is announced without moving the focus (WCAG 4.1.3).
String _lead(TripPhase f) {
  final done =
      f.currentStep == 0
          ? null
          : switch (f.option.legs[f.currentStep - 1]) {
            WalkLeg() => tx.arrivedToStop,
            WaitLeg(:final line) => tx.boardedOn(line),
            BusLeg(:final line) => tx.gotOffLine(line),
          };
  final step = tx.stepNofM(f.currentStep + 1, f.totalSteps);
  if (done == null) return '$step. ';
  // "¡Buen viaje!" already ends a sentence.
  final end = RegExp(r'[.!?]$').hasMatch(done) ? ' ' : '. ';
  return '$done$end$step. ';
}

class _Title extends StatelessWidget {
  final Widget icon;
  final String title;
  final String? detail;

  /// Said before the title ([_lead]).
  final String lead;

  /// Said after the detail (the bell, on the last stop).
  final String? then;
  const _Title({
    required this.icon,
    required this.title,
    required this.lead,
    this.detail,
    this.then,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final said = [
      '$lead$title',
      if (detail != null) detail!,
      if (then != null) then!,
    ].join('. ');
    return Semantics(
      header: true,
      // Flutter 3.38 on Android reads headingLevel, not header alone.
      headingLevel: 1,
      liveRegion: true,
      label: speak(said),
      excludeSemantics: true,
      child: Row(
        children: [
          icon,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: const ValueKey('trip-instruction'),
                  style: t.headlineSmall,
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail!,
                    key: const ValueKey('trip-detail'),
                    maxLines: linesFor(context, 2),
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String large;
  final String? small;
  final Color? color;
  const _Figure(this.large, {this.small, this.color});

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    // Always on one line: if it does not fit (English on a narrow phone) it
    // shrinks. Split across two lines, maxLines: 1 would cut off the number.
    final number = FittedBox(
      key: ValueKey(large),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        large,
        maxLines: 1,
        softWrap: false,
        style: look.title(
          TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            height: 1.15,
            color: color ?? c.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    if (largeText(context)) {
      // Large text: the figure and its note one under the other (side by
      // side the note ran off the card).
      return Column(
        key: const ValueKey('trip-figure'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          number,
          if (small != null)
            Text(
              small!,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: c.textSoft,
              ),
            ),
        ],
      );
    }
    return Row(
      key: const ValueKey('trip-figure'),
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        // Only the big figure animates, and only when it changes ("Faltan 9
        // paradas" -> "Faltan 8 paradas"): the new one slides up into place. The
        // old one leaves at once: fading out under the new one, two numbers
        // were read on top of each other (and a distance changes often).
        Flexible(
          child: AnimatedSwitcher(
            duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 260,
            ),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder:
                (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [if (current != null) current],
                ),
            // Solid from its first frame (it only slides up a little): fading
            // in, a figure that changes often would always look dim.
            transitionBuilder:
                (child, a) => ClipRect(
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.25),
                      end: Offset.zero,
                    ).animate(a),
                    child: child,
                  ),
                ),
            child: number,
          ),
        ),
        if (small != null) ...[
          const SizedBox(width: 12),
          Text(
            small!,
            maxLines: 1,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: c.textSoft,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _IconRound extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double? progress;
  const _IconRound(this.icon, this.color, {this.progress});

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final p = progress;
    return SizedBox(
      width: 54,
      height: 54,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
          ),
          if (p != null)
            SizedBox(
              width: 54,
              height: 54,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: p),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder:
                    (_, v, __) => CircularProgressIndicator(
                      key: const ValueKey('trip-progress'),
                      value: v,
                      strokeWidth: 3.5,
                      strokeCap: StrokeCap.round,
                      backgroundColor: c.separator,
                      color: color,
                    ),
              ),
            ),
          BIcon(icon, color: color, size: 26),
        ],
      ),
    );
  }
}

class _StepWalk extends StatelessWidget {
  final TripPhase f;
  final WalkLeg t;
  final String destinationName;
  const _StepWalk(this.f, this.t, this.destinationName);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final destination =
        t.towardStop != null
            ? tx.stop(stopName(t.towardStop!.name))
            : destinationName;
    final rest = f.progress.metersLeft ?? t.distanceMeters;
    final next =
        f.currentStep + 1 < f.totalSteps
            ? f.option.legs[f.currentStep + 1]
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          icon: _IconRound(
            Icons.directions_walk_rounded,
            c.walk,
            progress: f.progress.fraction ?? 0,
          ),
          title: t.isAtDestination ? tx.walksOnDestination : tx.walksToTheStop,
          detail: destination,
          lead: _lead(f),
        ),
        // With a bus coming, the first thing read is whether you make it
        // (docs/prioridades-visuales.md, section 4); how far you still have
        // to go moves under the track, on your side.
        if (!t.isAtDestination && f.busExpected != null) ...[
          const SizedBox(height: 12),
          _Verdict(f.busExpected!, secondsWalking(rest)),
          const SizedBox(height: 10),
          _BusThatComes(f.busExpected!, rest),
        ] else ...[
          const SizedBox(height: 12),
          _Figure(
            distance(rest),
            small: tx.walking(duration(secondsWalking(rest))),
          ),
        ],
        if ((t.isAtDestination || f.busExpected == null) &&
            next is WaitLeg) ...[
          const SizedBox(height: 10),
          _After(tx.afterWait(next.line)),
        ],
      ],
    );
  }
}

/// What comes next, in small print.
class _After extends StatelessWidget {
  final String text;
  const _After(this.text);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    return Row(
      children: [
        BIcon(
          Icons.subdirectory_arrow_right_rounded,
          size: 18,
          color: c.textFaint,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: linesFor(context, 1),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, color: c.textSoft),
          ),
        ),
      ],
    );
  }
}

/// Whether you make it to the stop before the bus.
enum RaceResult { spare, tight, late }

/// A bus slowly coming up to its stop (15 km/h): a live bus this close gets
/// there at least this fast.
const _busSlowMps = 4.0;

/// The race to the stop. Time to spare is said in the minutes the card
/// shows ("3 min" against "Pasa en 5 min" is 2 to spare). Late is said only
/// when the bus surely gets there first: "Pasa en 1 min" is anything up to
/// 60 s, and a live bus 60 m away is there in 15 s at most, so 50 m of
/// walking (36 s) does not make it, though both read "1 min". (Seen in
/// simulated mode: "Llegás justo: apurá el paso", and the bus left.)
(RaceResult, int) raceOf(BusInPath bus, int secondsUntilStop) {
  final spare = bus.minutes - (secondsUntilStop / 60).round();
  final meters = bus.metersUntilStop;
  // The latest the bus can be there. Its distance only says more in the
  // last minute: farther away, stops and traffic decide (a bus 600 m away
  // "in 5 min" is in traffic).
  final busLatest =
      bus.live && meters != null && bus.minutes <= 1
          ? math.min(60.0, meters / _busSlowMps)
          : bus.minutes * 60.0;
  if (busLatest < secondsUntilStop) return (RaceResult.late, spare);
  return (spare >= 2 ? RaceResult.spare : RaceResult.tight, spare);
}

/// Do you make it? Said first, large: with time to spare (green when the
/// time is live), just (amber: pick up the pace), or not (amber: the bus gets
/// there first).
class _Verdict extends StatelessWidget {
  final BusInPath bus;
  final int secondsUntilStop;
  const _Verdict(this.bus, this.secondsUntilStop);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final (result, spare) = raceOf(bus, secondsUntilStop);
    final (icon, text, color) = switch (result) {
      RaceResult.spare => (
        Icons.check_circle_rounded,
        tx.verdictSpare(minutes(spare)),
        bus.live ? c.live : c.text,
      ),
      RaceResult.tight => (
        Icons.directions_run_rounded,
        tx.verdictTight,
        c.alert,
      ),
      RaceResult.late => (
        Icons.directions_run_rounded,
        tx.verdictLate(bus.line),
        c.alert,
      ),
    };
    // Whether you make it can change on the way: said when it does.
    return Semantics(
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      child: Row(
        children: [
          BIcon(icon, size: 28, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              key: const ValueKey('trip-verdict'),
              maxLines: linesFor(context, 2),
              style: look.title(
                TextStyle(
                  fontSize: 22,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// While you walk to the stop: the race, drawn. One track with your stop in
/// the middle; you come from the left, the bus from the right, each as far
/// away as the time it still needs. Who gets there first is seen before
/// anything is read; under the track, the two times in words. Colors keep
/// their one meaning: blue is you, red the line, green/slate where the bus
/// time comes from (live / scheduled), amber only when it is tight.
class _BusThatComes extends StatelessWidget {
  final BusInPath bus;

  /// Meters you still have to walk to the stop.
  final int meters;
  const _BusThatComes(this.bus, this.meters);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final busSeconds = bus.minutes * 60;
    final secondsUntilStop = secondsWalking(meters);
    final source = bus.live ? c.live : c.scheduled;
    final mine = c.walk;
    // The race is drawn; said, it is the two times.
    final said = speak(
      '${distance(meters)}, ${tx.walking(duration(secondsUntilStop))}. '
      '${bus.line}: ${spokenEta(bus.minutes, live: bus.live, exact: true)}',
    );
    return Semantics(
      label: said,
      excludeSemantics: true,
      child: Layer(
        key: const ValueKey('trip-incoming-bus'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 34,
              child: _RaceTrack(
                you: secondsUntilStop,
                bus: busSeconds,
                line: bus.line,
                live: bus.live,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        BIcon(
                          Icons.directions_walk_rounded,
                          size: 18,
                          color: mine,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${distance(meters)} · ${duration(secondsUntilStop)}',
                          key: const ValueKey('trip-race'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: mine,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      children: [
                        if (bus.live)
                          LiveDot(color: source, size: 8)
                        else
                          BIcon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: source,
                          ),
                        const SizedBox(width: 4),
                        Text(
                          tx.passesInShort(bus.minutes, live: bus.live),
                          key: const ValueKey('trip-incoming-bus-eta'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: source,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the race track last put you and the bus (0 at the stop, 1 at the
/// end of its half), for tests.
@visibleForTesting
({double you, double bus})? raceShown;

/// The race track: the stop in the middle, you on the left and the bus on
/// the right at distances proportional to the seconds each still needs.
/// The positions glide when the times change (a new GPS fix, a bus reading).
class _RaceTrack extends StatefulWidget {
  final int you;
  final int bus;
  final String line;
  final bool live;
  const _RaceTrack({
    required this.you,
    required this.bus,
    required this.line,
    required this.live,
  });

  @override
  State<_RaceTrack> createState() => _RaceTrackState();
}

class _RaceTrackState extends State<_RaceTrack> {
  /// Seconds per half of the track. Set by the longer of the two times (never
  /// under a minute, so a stop a few seconds away does not look like a jump)
  /// and kept while the same bus comes: it only grows (a bus running late),
  /// never shrinks, or each minute the bus gains would push your dot back.
  double? _scale;

  @override
  void didUpdateWidget(_RaceTrack old) {
    super.didUpdateWidget(old);
    if (old.line != widget.line) _scale = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final you = widget.you, bus = widget.bus;
    final needed = math.max(60, math.max(you, bus)) * 1.08;
    final scale = _scale = math.max(_scale ?? 0, needed);
    final reduce = MediaQuery.of(context).disableAnimations;
    raceShown = (you: you / scale, bus: bus / scale);
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: Offset(you / scale, bus / scale)),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder:
          (context, f, _) => CustomPaint(
            painter: _RacePainter(
              font: DefaultTextStyle.of(context).style,
              you: f.dx.clamp(0.0, 1.0),
              bus: f.dy.clamp(0.0, 1.0),
              line: widget.line,
              live: widget.live,
              c: c,
            ),
          ),
    );
  }
}

class _RacePainter extends CustomPainter {
  /// The app's text style, so the line number is drawn in its typeface.
  final TextStyle font;
  final double you;
  final double bus;
  final String line;
  final bool live;
  final BondiColors c;
  _RacePainter({
    required this.font,
    required this.you,
    required this.bus,
    required this.line,
    required this.live,
    required this.c,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final mid = size.width / 2;
    final label = TextPainter(
      text: TextSpan(
        text: line,
        style: font.merge(
          TextStyle(
            color: BondiColors.onFill(c.bus),
            fontSize: 13,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
            decoration: TextDecoration.none,
          ),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final badge = Size(math.max(34, label.width + 16), 24);
    final leftSpan = mid - 12;
    final rightSpan = size.width - mid - badge.width / 2 - 2;
    final xYou = mid - leftSpan * you;
    final xBus = mid + rightSpan * bus;

    // The rail: the whole way, faint.
    canvas.drawLine(
      Offset(4, y),
      Offset(size.width - 4, y),
      Paint()
        ..color = c.separator
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    // The bus's way to the stop: a red stroke, as on the map.
    canvas.drawLine(
      Offset(mid, y),
      Offset(xBus, y),
      Paint()
        ..color = c.bus
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    // Your way to the stop: blue dots, as on the map.
    final dots = Paint()..color = c.walk;
    for (var x = mid - 8; x > xYou + 6; x -= 8) {
      canvas.drawCircle(Offset(x, y), 2.2, dots);
    }
    // The stop: a red ring, like the boarding stop on the map.
    canvas.drawCircle(Offset(mid, y), 8.5, Paint()..color = c.sheetSolid);
    canvas.drawCircle(
      Offset(mid, y),
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = c.bus,
    );
    // The bus: its line badge, with the live ring.
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(xBus, y),
        width: badge.width,
        height: badge.height,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      r.shift(const Offset(0, 1.5)),
      Paint()
        ..color = c.shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawRRect(r, Paint()..color = c.bus);
    if (live) {
      canvas.drawRRect(
        r.inflate(2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.live,
      );
    }
    label.paint(canvas, Offset(xBus - label.width / 2, y - label.height / 2));
    // You: the blue dot with a white ring, as on the map.
    canvas.drawCircle(
      Offset(xYou, y),
      12,
      Paint()..color = c.walk.withValues(alpha: 0.16),
    );
    canvas.drawCircle(Offset(xYou, y), 8, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(xYou, y), 6, Paint()..color = c.walk);
  }

  @override
  bool shouldRepaint(_RacePainter o) =>
      o.you != you ||
      o.bus != bus ||
      o.line != line ||
      o.live != live ||
      o.c != c;
}

class _StepWait extends StatefulWidget {
  final TripPhase f;
  final WaitLeg t;
  const _StepWait(this.f, this.t);

  @override
  State<_StepWait> createState() => _StepWaitState();
}

class _StepWaitState extends State<_StepWait> {
  /// The greatest distance at which we saw the bus in this step: the 0% of the track.
  int? _startMeters;

  /// The live bus was about to arrive. Once it reaches the stop it stops
  /// "coming" (the source no longer reports it): it is not "no data", it arrived.
  bool _wasArriving = false;

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final f = widget.f, t = widget.t;
    final bus = f.busExpected;
    final meters = bus != null && bus.live ? bus.metersUntilStop : null;
    if (meters != null && meters > (_startMeters ?? 0)) {
      _startMeters = meters;
    }
    if (bus != null && bus.live) {
      _wasArriving = bus.minutes <= 1 || (meters != null && meters <= 300);
    }
    final arrived = bus == null && _wasArriving;
    final start = _startMeters;
    final Widget figure;
    if (arrived) {
      figure = Row(
        key: const ValueKey('trip-bus-arrived'),
        children: [
          LiveDot(size: 11, color: c.live),
          const SizedBox(width: 6),
          Expanded(child: _Figure(tx.arrivedYourBus, color: c.live)),
        ],
      );
    } else if (bus != null && bus.live) {
      figure = Row(
        children: [
          LiveDot(size: 11, color: c.live),
          const SizedBox(width: 6),
          Expanded(
            child: _Figure(
              bus.minutes <= 0
                  ? tx.arriving
                  : tx.arrivesIn(minutes(bus.minutes)),
              small: meters != null ? tx.toDistance(distance(meters)) : null,
              color: c.live,
            ),
          ),
        ],
      );
    } else if (bus != null) {
      figure = _Figure(
        tx.inApprox(bus.minutes),
        small: tx.perSchedule,
        color: c.scheduled,
      );
    } else {
      figure = Text(
        tx.withoutDataBus,
        key: const ValueKey('trip-no-data'),
        style: TextStyle(fontSize: 16, color: c.textSoft),
      );
    }
    // Said: the bus and when it comes, in steps a voice can follow
    // ([spokenEta]); a live region, so it speaks when that changes.
    final eta = switch (bus) {
      _ when arrived => '${tx.arrivedYourBus} ${tx.waveAndBoard}',
      null => tx.withoutDataBus,
      BusInPath(live: true) =>
        '${t.line}: ${spokenEta(bus.minutes, live: true)}',
      _ =>
        '${t.line}: ${spokenEta(bus.minutes, live: false)}, ${tx.perSchedule}',
    };
    final saidFigure = Semantics(
      liveRegion: true,
      label: speak(eta),
      excludeSemantics: true,
      child: figure,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          icon: BadgeLine(t.line, large: true),
          lead: _lead(f),
          title: tx.wait(t.line),
          detail: [
            if (t.destinationLine != null)
              tx.toward(capitalize(t.destinationLine!)),
            tx.stop(stopName(t.stop.name)),
          ].join(' · '),
        ),
        const SizedBox(height: 12),
        saidFigure,
        if ((meters != null || arrived) && start != null) ...[
          const SizedBox(height: 14),
          _TrackBus(meters: meters ?? 0, metersStart: start),
        ],
        if (arrived) ...[
          const SizedBox(height: 12),
          // Said with "your bus is here" above.
          ExcludeSemantics(
            child: Text(
              tx.waveAndBoard,
              style: TextStyle(fontSize: 15, color: c.textSoft),
            ),
          ),
        ] else if (bus != null) ...[
          const SizedBox(height: 12),
          MergeSemantics(
            child: Row(
              children: [
                _Label(
                  bus.live ? tx.liveUpper : tx.scheduleUpper,
                  color: bus.live ? c.live : c.scheduled,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bus.live ? tx.makeSign : tx.canVary,
                    maxLines: linesFor(context, 1),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: c.textSoft),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  final Color color;
  const _Label(this.text, {required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.13),
      borderRadius: rr(8),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
        // On its own tint the color loses contrast: the nearest shade that
        // still reads on it.
        color: legibleOn(color, [
          for (final g in BondiColors.of(context).grounds)
            Color.alphaBlend(color.withValues(alpha: 0.13), g),
        ]),
      ),
    ),
  );
}

/// The bus approaching your stop: a track with the bus moving along it.
class _TrackBus extends StatelessWidget {
  final int meters;
  final int metersStart;
  const _TrackBus({required this.meters, required this.metersStart});

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final advance =
        metersStart <= 0 ? 1.0 : (1 - meters / metersStart).clamp(0.0, 1.0);
    const icon = 30.0, stop = 26.0;
    return Semantics(
      label: tx.busToDistance(distance(meters)),
      excludeSemantics: true,
      child: SizedBox(
        key: const ValueKey('trip-bus-track'),
        height: icon,
        child: LayoutBuilder(
          builder: (context, box) {
            final route = box.maxWidth - icon - stop;
            return TweenAnimationBuilder<double>(
              tween: Tween(end: advance),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeInOut,
              builder:
                  (context, v, _) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Track: what has been covered in green, what is left in gray.
                      Positioned(
                        left: icon / 2,
                        right: stop / 2,
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: c.separator,
                            borderRadius: rr(2),
                          ),
                        ),
                      ),
                      Positioned(
                        left: icon / 2,
                        width: route * v + 1,
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: c.live,
                            borderRadius: rr(2),
                          ),
                        ),
                      ),
                      // Your stop, at the end.
                      Positioned(
                        right: 0,
                        child: Container(
                          width: stop,
                          height: stop,
                          decoration: BoxDecoration(
                            color: c.sheetSolid,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.bus, width: 3),
                          ),
                          child: BIcon(
                            Icons.north_rounded,
                            size: 14,
                            color: c.bus,
                          ),
                        ),
                      ),
                      Positioned(
                        left: route * v,
                        child: Container(
                          width: icon,
                          height: icon,
                          decoration: BoxDecoration(
                            color: c.bus,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.live, width: 2.5),
                          ),
                          child: BIcon(
                            Icons.directions_bus_rounded,
                            size: 16,
                            color: BondiColors.onFill(c.bus),
                          ),
                        ),
                      ),
                    ],
                  ),
            );
          },
        ),
      ),
    );
  }
}

class _StepBus extends StatelessWidget {
  final TripPhase f;
  final BusLeg t;
  const _StepBus(this.f, this.t);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final missing = f.progress.stopsLeft;
    final last = missing == 0;
    final next = f.progress.nextStop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          icon: BadgeLine(t.line, large: true),
          lead: _lead(f),
          title: last ? tx.getOffAtNext : tx.travelsIn(t.line),
          detail: tx.getOffAt(stopName(t.alighting.name)),
          then: last ? tx.ringsTheBell : null,
        ),
        const SizedBox(height: 12),
        if (last)
          // Said in the heading ("¡Bajate en la próxima! … Tocá el timbre").
          ExcludeSemantics(
            child: Container(
              key: const ValueKey('trip-get-off'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: c.bus, borderRadius: rr(16)),
              child: Row(
                children: [
                  BIcon(
                    Icons.notifications_active_rounded,
                    color: BondiColors.onFill(c.bus),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tx.ringsTheBell,
                      style: TextStyle(
                        color: BondiColors.onFill(c.bus),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          // Said as one: the stops left and the next one, spoken at each
          // stop (a blind rider counts them; the driver may not call them).
          Semantics(
            liveRegion: true,
            label: speak(
              [
                missing == null
                    ? distance(t.distanceMeters)
                    : tx.missingToGetOff(stops(missing + 1)),
                if (next != null && next.id != t.alighting.id)
                  tx.nextStopIs(stopName(next.name)),
              ].join('. '),
            ),
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Figure(
                  missing == null
                      ? distance(t.distanceMeters)
                      : tx.missing(stops(missing + 1)),
                  small:
                      f.progress.metersLeft != null
                          ? distance(f.progress.metersLeft!)
                          : null,
                ),
                if (missing != null) ...[
                  const SizedBox(height: 10),
                  _StripStops(
                    total: t.stopsIntermediate.length + 1,
                    missing: missing,
                  ),
                ],
                if (next != null && next.id != t.alighting.id) ...[
                  const SizedBox(height: 8),
                  Row(
                    key: const ValueKey('trip-next'),
                    children: [
                      _Label(tx.nextUpper, color: c.bus),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          stopName(next.name),
                          maxLines: linesFor(context, 1),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: c.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The stops of the bus leg as a line of dots: the ones already passed,
/// where you are headed, and yours at the end.
class _StripStops extends StatelessWidget {
  final int total;
  final int missing;
  const _StripStops({required this.total, required this.missing});

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    return Semantics(
      label: tx.missingToGetOff(stops(missing + 1)),
      excludeSemantics: true,
      child: SizedBox(
        key: const ValueKey('trip-stop-strip'),
        height: 24,
        width: double.infinity,
        child: CustomPaint(
          painter: _PainterStripStops(
            total: total,
            doneCount: (total - missing - 1).clamp(0, total),
            bus: c.bus,
            done: c.textFaint,
            background: c.sheetSolid,
            ink: c.text,
          ),
        ),
      ),
    );
  }
}

class _PainterStripStops extends CustomPainter {
  final int total, doneCount;
  final Color bus, done, background, ink;
  _PainterStripStops({
    required this.total,
    required this.doneCount,
    required this.bus,
    required this.done,
    required this.background,
    required this.ink,
  });

  @override
  void paint(Canvas c, Size s) {
    final y = s.height / 2;
    const margin = 10.0;
    final width = s.width - 2 * margin;
    // 0 = the boarding, [total] = your stop.
    double x(num i) => margin + width * i / math.max(1, total);
    final you = x(doneCount + 0.5);
    Paint stroke(Color color) =>
        Paint()
          ..color = color
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
    c.drawLine(
      Offset(margin, y),
      Offset(you, y),
      stroke(done.withValues(alpha: 0.45)),
    );
    c.drawLine(Offset(you, y), Offset(x(total), y), stroke(bus));
    // Intermediate stops, thinned out if there are many.
    final jump = total > 28 ? 2 : 1;
    for (var i = 1; i < total; i += jump) {
      final p = Offset(x(i), y);
      final past = i <= doneCount;
      final next = i == doneCount + 1;
      final r = next ? 5.5 : 3.2;
      c.drawCircle(p, r, Paint()..color = background);
      c.drawCircle(
        p,
        r,
        Paint()
          ..color = past ? done : bus
          ..style = PaintingStyle.stroke
          ..strokeWidth = next ? 2.6 : 1.8,
      );
    }
    // Your stop.
    final end = Offset(x(total), y);
    c.drawCircle(end, 9, Paint()..color = ink);
    c.drawCircle(end, 3.8, Paint()..color = background);
    // You, on the bus.
    c.drawCircle(Offset(you, y), 7.5, Paint()..color = background);
    c.drawCircle(Offset(you, y), 5, Paint()..color = bus);
  }

  @override
  bool shouldRepaint(_PainterStripStops o) =>
      o.total != total ||
      o.doneCount != doneCount ||
      o.bus != bus ||
      o.background != background;
}

// ---------------------------------------------------------------------------
// Bottom bar: finish, itinerary and manual fallback
// ---------------------------------------------------------------------------

class _BottomBar extends ConsumerWidget {
  final TripPhase f;
  final String destination;
  const _BottomBar(this.f, this.destination);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final t = f.currentLeg;
    final isLast = f.currentStep == f.totalSteps - 1;
    final text = switch (t) {
      WalkLeg() when isLast => tx.alreadyArrived,
      WalkLeg() => tx.alreadyAtTheStop,
      WaitLeg() => tx.alreadyBoarded,
      BusLeg() => tx.alreadyGotOff,
    };
    return Row(
      children: [
        SheetButton(
          key: const ValueKey('trip-finish'),
          icon: Icons.close_rounded,
          label: tx.finishTrip,
          onTap: () => _confirmFinish(context, ref),
        ),
        const SizedBox(width: 10),
        SheetButton(
          key: const ValueKey('trip-itinerary'),
          icon: Icons.format_list_bulleted_rounded,
          label: tx.seeWholeTrip,
          onTap: () => showItinerary(context, f, destination),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Pressable(
            child: Sheet(
              padding: EdgeInsets.zero,
              radio: rr(26),
              elevated: false,
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  button: true,
                  child: InkWell(
                    key: const ValueKey('trip-confirm-step'),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(appActionsProvider).confirmCurrentStep();
                    },
                    // At least a 52 dp target; taller when large text takes
                    // two lines (it was cut: "Ya estoy en l…").
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            BIcon(
                              Icons.check_rounded,
                              size: 20,
                              color: c.textSoft,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                look.caps(text),
                                semanticsLabel: text,
                                maxLines: linesFor(context, 1),
                                overflow: TextOverflow.ellipsis,
                                style: look.label(
                                  TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: c.text,
                                  ),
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
      ],
    );
  }

  Future<void> _confirmFinish(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(tx.finishQuestion),
            content: Text(tx.finishText),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tx.follow),
              ),
              TextButton(
                key: const ValueKey('trip-finish-confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(
                  foregroundColor: BondiColors.of(ctx).danger,
                ),
                child: Text(tx.finish),
              ),
            ],
          ),
    );
    if (ok == true) ref.read(appActionsProvider).finishTrip();
  }
}

// ---------------------------------------------------------------------------
// Arrival
// ---------------------------------------------------------------------------

class _Arrival extends ConsumerStatefulWidget {
  final TripPhase f;
  final String destination;
  const _Arrival(this.f, this.destination);

  @override
  ConsumerState<_Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends ConsumerState<_Arrival> {
  Timer? _close;

  @override
  void initState() {
    super.initState();
    _close = Timer(const Duration(seconds: 12), () {
      if (mounted) ref.read(appActionsProvider).closeArrival();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final t = Theme.of(context).textTheme;
    final f = widget.f;
    final seconds = f.end?.difference(f.start).inSeconds;
    // In Boleto the ticket gets punched: a round ink stamp, a little askew.
    final check =
        look.printed
            ? const _ArrivalStamp()
            : Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: c.live.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: BIcon(Icons.check_rounded, color: c.live, size: 42),
            );
    return Sheet(
      key: const ValueKey('trip-arrival'),
      radio: rr(28),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child:
                MediaQuery.disableAnimationsOf(context)
                    ? check
                    : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 750),
                      curve: Curves.elasticOut,
                      builder:
                          (_, v, child) =>
                              Transform.scale(scale: v, child: child),
                      child: check,
                    ),
          ),
          const SizedBox(height: 16),
          // The end, announced (a live region) and a heading.
          Semantics(
            header: true,
            headingLevel: 1,
            liveRegion: true,
            label: speak('${tx.arrived} ${widget.destination}'),
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tx.arrived,
                  textAlign: TextAlign.center,
                  style: t.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.destination,
                  key: const ValueKey('trip-arrival-destination'),
                  textAlign: TextAlign.center,
                  style: t.titleMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (seconds != null)
                _Fact(
                  Icons.schedule_rounded,
                  duration(seconds),
                  said: tx.tripTook(duration(seconds)),
                ),
              if (f.option.walkMeters > 0)
                _Fact(
                  Icons.directions_walk_rounded,
                  distance(f.option.walkMeters),
                  said: tx.onFoot(distance(f.option.walkMeters)),
                ),
              for (final l in f.option.lines) BadgeLine(l),
            ],
          ),
          const SizedBox(height: 22),
          FilledButton(
            key: const ValueKey('trip-done'),
            onPressed: () => ref.read(appActionsProvider).closeArrival(),
            child: Text(look.caps(tx.ready), semanticsLabel: tx.ready),
          ),
        ],
      ),
    );
  }
}

/// Boleto's arrival mark: the round stamp a ticket gets when it is used,
/// double ring in green ink with the check in the middle.
class _ArrivalStamp extends StatelessWidget {
  const _ArrivalStamp();

  @override
  Widget build(BuildContext context) {
    final ink = BondiColors.of(context).live;
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        key: const ValueKey('trip-arrival-stamp'),
        width: 78,
        height: 78,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: ink.withValues(alpha: 0.85), width: 2.4),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ink.withValues(alpha: 0.6), width: 1.2),
          ),
          child: BIcon(Icons.check_rounded, color: ink, size: 40),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;

  /// What the icon means, said: "24 min" alone says nothing.
  final String said;
  const _Fact(this.icon, this.text, {required this.said});

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    return Semantics(
      label: said,
      excludeSemantics: true,
      child: Layer(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        radio: rr(10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BIcon(icon, size: 16, color: c.textSoft),
            const SizedBox(width: 5),
            Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
