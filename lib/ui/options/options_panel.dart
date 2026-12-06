// Options phase: the recommended one in front; the others one swipe away.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contract/app_state.dart';
import '../../contract/providers.dart';
import '../common.dart';
import '../spoken.dart';
import '../ui_status.dart';
import '../formats.dart';
import '../theme/badges.dart';
import '../theme/app_theme.dart';
import '../theme/sheet.dart';
import '../texts/texts.dart';
import 'option_story.dart';
import '../theme/glyphs.dart';
import '../theme/look.dart';
import '../settings.dart';

class OptionsPanel extends ConsumerWidget {
  const OptionsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(appStateProvider);
    final phase = status.phase;
    if (phase is! OptionsPhase) return const SizedBox.shrink();
    return SafeArea(
      child: Stack(
        children: [
          Positioned(
            left: 12,
            right: 12,
            top: 8,
            child: _Header(status.search),
          ),
          Positioned(
            right: 16,
            bottom: ref.watch(heightSheetOptionsProvider) + 20,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                OptionsCameraButton(),
                SizedBox(height: 12),
                RecenterButton(),
              ],
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Measured(
              onChange:
                  (t) =>
                      ref.read(heightSheetOptionsProvider.notifier).state =
                          t.height,
              child: _Sheet(phase),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  final Search search;
  const _Header(this.search);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final t = Theme.of(context).textTheme;
    return Sheet(
      key: const ValueKey('options-header'),
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      radio: rr(26),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('options-close'),
            tooltip: tx.back,
            onPressed: () {
              ref.read(optionFocusedProvider.notifier).state = null;
              ref.read(appActionsProvider).closeOptions();
            },
            icon: const BIcon(Icons.arrow_back_rounded),
          ),
          Expanded(
            child: Semantics(
              button: true,
              hint: tx.changeDestination,
              child: InkWell(
                key: const ValueKey('options-edit'),
                borderRadius: rr(12),
                onTap:
                    () =>
                        ref.read(searchOpenProvider.notifier).state =
                            SearchField.destination,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.from(pointName(search.origin)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(fontSize: 14),
                      ),
                      Text(
                        pointName(search.destination),
                        maxLines: linesFor(context, 1),
                        overflow: TextOverflow.ellipsis,
                        style: look.title(
                          t.titleMedium!.copyWith(fontSize: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('options-preference'),
            tooltip: tx.settingsTitle,
            onPressed: () => showSettings(context, ref),
            icon: BIcon(Icons.tune_rounded, color: c.text),
          ),
        ],
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  final OptionsPhase phase;
  const _Sheet(this.phase);

  @override
  Widget build(BuildContext context) {
    return Sheet(
      key: const ValueKey('options-sheet'),
      padding: EdgeInsets.zero,
      radio: rr(30),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.bottomCenter,
        child: switch (phase.status) {
          OptionsStatus.loading => const _Loading(),
          OptionsStatus.error => _WithoutOptions(
            icon: Icons.cloud_off_rounded,
            title: tx.errorPlanTitle,
            text: tx.errorPlanText,
            retry: true,
          ),
          OptionsStatus.withoutResults => _WithoutOptions(
            icon: Icons.directions_bus_outlined,
            title: tx.withoutTripsTitle,
            text: tx.withoutTripsText,
            retry: false,
          ),
          OptionsStatus.ready => _Carousel(
            phase,
            // A new list (another ranking, or "Ver más") is a new carousel.
            key: ValueKey('${phase.options.first.id}/${phase.options.length}'),
          ),
        },
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      key: const ValueKey('options-loading'),
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: rr(4),
            child: const SizedBox(
              width: 120,
              child: LinearProgressIndicator(minHeight: 4),
            ),
          ),
          const SizedBox(height: 20),
          Text(tx.searchingTrip, style: t.titleLarge),
        ],
      ),
    );
  }
}

class _WithoutOptions extends ConsumerWidget {
  final IconData icon;
  final String title;
  final String text;
  final bool retry;
  const _WithoutOptions({
    required this.icon,
    required this.title,
    required this.text,
    required this.retry,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
      key: const ValueKey('options-empty'),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BIcon(icon, size: 38, color: c.textFaint),
          const SizedBox(height: 12),
          Text(title, style: t.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(text, style: t.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () {
              if (retry) {
                ref.read(appActionsProvider).searchTrips();
              } else {
                ref.read(searchOpenProvider.notifier).state =
                    SearchField.destination;
              }
            },
            child: Text(retry ? tx.retry : tx.changeDestination),
          ),
        ],
      ),
    );
  }
}

class _Carousel extends ConsumerStatefulWidget {
  final OptionsPhase phase;
  const _Carousel(this.phase, {super.key});

  @override
  ConsumerState<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends ConsumerState<_Carousel> {
  late final PageController _pages;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final ops = widget.phase.options;
    final previous = ref.read(optionFocusedProvider);
    var i = ops.indexWhere((o) => o.id == previous);
    if (i < 0) i = ops.indexWhere((o) => o.recommended);
    _index = i < 0 ? 0 : i;
    _pages = PageController(initialPage: _index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus(_index));
  }

  void _focus(int i) {
    final ops = widget.phase.options;
    if (i >= ops.length) return;
    if (i != _index) HapticFeedback.selectionClick();
    setState(() => _index = i);
    ref.read(optionFocusedProvider.notifier).state = ops[i].id;
    ref.read(appActionsProvider).focusOption(ops[i].id);
  }

  void _goTo(int i) => _pages.animateToPage(
    i,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// "Ver más opciones": the rest join the carousel, which moves to the
  /// first of them.
  /// "Ver más opciones": the rest join the list. The carousel is built
  /// again for the longer list (its key changes) and starts on the first of
  /// them: a PageView kept mounted did not measure the new cards.
  void _more() {
    final first = widget.phase.more.firstOrNull;
    if (first != null) {
      ref.read(optionFocusedProvider.notifier).state = first.id;
    }
    ref.read(appActionsProvider).showMoreOptions();
  }

  @override
  Widget build(BuildContext context) {
    final ops = widget.phase.options;
    final current = ops[_index.clamp(0, ops.length - 1)];
    // The card height grows with the system text size (accessibility).
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.2);
    final all = [...ops, ...widget.phase.more];
    final preference = ref.watch(appStateProvider).preference;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHandle(),
        _Choices(options: ops, current: _index, onPick: _goTo),
        // Boleto: the ticket tears here, between the choices and the card.
        const Perforation(),
        LayoutBuilder(
          builder: (context, box) {
            final stories = [
              for (final o in ops) storyOf(o, all, preference: preference),
            ];
            // The story is as tall as the longest card of this trip needs
            // (all cards the same, so swiping does not make the panel jump):
            // no room kept for a line no card uses.
            final lines = _StoryLines.of(context, stories, box.maxWidth - 48);
            return SizedBox(
              // With large text the summary and the stop under it may take
              // a second line each.
              height:
                  (206 - 92) * scale +
                  lines.height(scale) +
                  (largeText(context) ? 2 * 19 * scale : 0),
              child: PageView.builder(
                key: const ValueKey('options-carousel'),
                controller: _pages,
                itemCount: ops.length,
                onPageChanged: _focus,
                itemBuilder:
                    (context, i) => _CardOption(
                      ops[i],
                      story: stories[i],
                      scale: scale,
                      lines: lines,
                    ),
              ),
            );
          },
        ),
        _Footer(
          total: ops.length,
          current: _index,
          more: widget.phase.more.length,
          onPrevious: _index > 0 ? () => _goTo(_index - 1) : null,
          onNext: _index < ops.length - 1 ? () => _goTo(_index + 1) : null,
          onMore: _more,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: rr(20),
              boxShadow: [
                BoxShadow(
                  color: BondiColors.of(context).shadow,
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                  spreadRadius: -6,
                ),
              ],
            ),
            child: FilledButton.icon(
              key: const ValueKey('start-trip'),
              onPressed: () {
                HapticFeedback.mediumImpact();
                ref.read(appActionsProvider).startTrip(current.id);
              },
              icon: const BIcon(Icons.navigation_rounded),
              label: Text(
                look.caps(tx.startTrip),
                semanticsLabel: tx.startTrip,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Quick choices when the options disagree: one button for each reason to
/// choose, with what it gains against the other choices ("⚡ Llegás antes /
/// 08:42 · 6 min menos", "🚶 Caminás menos / 4 cuadras menos"), each taking
/// the carousel to its card. They are buttons, chosen or not: a filled shape
/// with a rim, 58 dp tall; the one whose card is on screen fills with ink.
/// Only the criteria that separate options appear (the logic marks them).
class _Choices extends StatelessWidget {
  final List<TripOption> options;
  final int current;
  final ValueChanged<int> onPick;
  const _Choices({
    required this.options,
    required this.current,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final picks = <(OptionEdge, int)>[
      for (final edge in OptionEdge.values)
        for (var i = 0; i < options.length; i++)
          if (options[i].edges.contains(edge)) (edge, i),
    ];
    if (picks.length < 2) return const SizedBox(height: 4);
    // Three in a phone's width: labels in two lines, so the buttons grow.
    final tall = picks.length > 2 && MediaQuery.sizeOf(context).width < 520;
    return Semantics(
      container: true,
      label: tx.chooseBy,
      child: Padding(
        key: const ValueKey('option-choices'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(
          children: [
            for (final (k, (edge, i)) in picks.indexed) ...[
              if (k > 0) const SizedBox(width: 8),
              Expanded(
                child: _Choice(
                  edge: edge,
                  height: tall ? 74 : 58,
                  detail: _detail(edge, options[i], options),
                  label: switch (edge) {
                    OptionEdge.arrivesFirst => tx.edgeArrivesFirst,
                    OptionEdge.fewerTransfers =>
                      options[i].transfers == 0
                          ? tx.edgeDirect
                          : tx.edgeFewerTransfers,
                    OptionEdge.lessWalking => tx.edgeLessWalking,
                  },
                  selected: i == current,
                  onTap: () => onPick(i),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What a choice gains, in numbers: "08:42 · 6 min menos", "4 cuadras
/// menos", "un cambio menos". Against the recommended one, as the cards say
/// it ("hay una que llega 5 min antes" and "5 min menos", never two
/// figures for one difference); the recommended one, against the best of
/// the others.
String _detail(OptionEdge edge, TripOption o, List<TripOption> options) {
  final rec = options.where((x) => x.recommended).firstOrNull;
  final others = [
    if (rec != null && rec.id != o.id)
      rec
    else
      for (final x in options)
        if (x.id != o.id) x,
  ];
  switch (edge) {
    case OptionEdge.arrivesFirst:
      final next = others
          .map((x) => x.arrival)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final m = (next.difference(o.arrival).inSeconds / 60).round();
      return tx.choiceEarlier(time(o.arrival), m >= 1 ? minutes(m) : null);
    case OptionEdge.lessWalking:
      final least = others.map((x) => x.walkMeters).reduce(math.min);
      return tx.choiceWalkLess(least - o.walkMeters);
    case OptionEdge.fewerTransfers:
      final fewest = others.map((x) => x.transfers).reduce(math.min);
      return tx.choiceFewerChanges(fewest - o.transfers);
  }
}

class _Choice extends StatelessWidget {
  final OptionEdge edge;
  final String label;
  final String detail;

  /// Taller when the label may take two lines.
  final double height;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({
    required this.edge,
    required this.label,
    required this.detail,
    required this.height,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final fg = selected ? c.overAction : c.text;
    // Boleto: a rubber stamp. Unchosen, an inked outline on the paper;
    // chosen, a solid stamp pressed a little crooked, with a short thump.
    final printed = look.printed;
    final shape = RoundedRectangleBorder(
      borderRadius: rr(14),
      side: BorderSide(
        color:
            selected
                ? c.action
                : c.text.withValues(alpha: printed ? 0.55 : 0.18),
        width: printed ? 1.5 : 1.2,
      ),
    );
    final button = _button(context, c, fg, shape, printed);
    if (!printed) return button;
    return TweenAnimationBuilder<double>(
      key: ValueKey(selected),
      tween: Tween(begin: selected ? 1.12 : 1, end: 1),
      duration: Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 190,
      ),
      curve: Curves.easeOutCubic,
      builder:
          (context, v, child) => Transform.rotate(
            angle: selected ? -0.022 : 0,
            child: Transform.scale(scale: v, child: child),
          ),
      child: button,
    );
  }

  Widget _button(
    BuildContext context,
    BondiColors c,
    Color fg,
    ShapeBorder shape,
    bool printed,
  ) {
    void choose() {
      HapticFeedback.selectionClick();
      onTap();
    }

    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $detail',
      // Given here: the tap below is excluded with its words.
      onTap: choose,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.action : (printed ? Colors.transparent : c.layer),
        shape: shape,
        child: InkWell(
          key: ValueKey('choice-${edge.name}'),
          customBorder: shape,
          onTap: choose,
          // Two lines: what it is for, and what it gains in numbers. The icon
          // beside the label when it fits at full size; when three choices
          // share a narrow row, the label alone (a label shrunk to fit was
          // hard to read: seen in the Cerro → Tres Cruces video). The words
          // say what it is; the icon is a help.
          child: SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, box) {
                final icon = BIcon(
                  switch (edge) {
                    OptionEdge.arrivesFirst => Icons.bolt_rounded,
                    OptionEdge.fewerTransfers => Icons.directions_bus_rounded,
                    OptionEdge.lessWalking => Icons.directions_walk_rounded,
                  },
                  size: 18,
                  color: fg,
                );
                final style = DefaultTextStyle.of(context).style.merge(
                  look.label(
                    TextStyle(
                      fontSize: printed ? 15.5 : 14.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                );
                final label = look.caps(this.label);
                final width =
                    (TextPainter(
                      text: TextSpan(text: label, style: style),
                      textDirection: TextDirection.ltr,
                      textScaler: MediaQuery.textScalerOf(context),
                      maxLines: 1,
                    )..layout()).width;
                final beside = 16 + 18 + 5 + width <= box.maxWidth;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (beside)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              icon,
                              const SizedBox(width: 5),
                              Text(label, maxLines: 1, style: style),
                            ],
                          )
                        else
                          SizedBox(
                            width: box.maxWidth - 12,
                            child: Text(
                              label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: style.copyWith(fontSize: 14, height: 1.1),
                            ),
                          ),
                        const SizedBox(height: 2),
                        // The numbers give way before the label does.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth - 12,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              detail,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: fg.withValues(alpha: 0.82),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the cards: "‹ • • • ›" (arrows for those who don't discover the
/// swipe) and, when some options wait out of the way, the button for them.
class _Footer extends StatelessWidget {
  final int total;
  final int current;
  final int more;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onMore;
  const _Footer({
    required this.total,
    required this.current,
    required this.more,
    required this.onPrevious,
    required this.onNext,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final pager = _Pager(
      total: total,
      current: current,
      onPrevious: onPrevious,
      onNext: onNext,
    );
    if (more == 0) return pager;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
      child: Row(
        children: [
          if (total > 1) pager,
          const Spacer(),
          OutlinedButton.icon(
            key: const ValueKey('options-more'),
            onPressed: onMore,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              foregroundColor: c.text,
              side: BorderSide(color: c.text.withValues(alpha: 0.22)),
              shape: RoundedRectangleBorder(borderRadius: rr(14)),
            ),
            icon: const BIcon(Icons.expand_more_rounded, size: 20),
            label: Text(
              look.caps(tx.seeMoreOptions(more)),
              semanticsLabel: tx.seeMoreOptions(more),
              style: look.label(const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// "‹ • • • ›": where you are in the carousel.
class _Pager extends StatelessWidget {
  final int total;
  final int current;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  const _Pager({
    required this.total,
    required this.current,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    if (total <= 1) return const SizedBox(height: 8);
    Widget arrow(IconData i, VoidCallback? f, String label) => IconButton(
      onPressed: f,
      tooltip: label,
      visualDensity: VisualDensity.compact,
      icon: BIcon(i, size: 22),
      color: c.text,
      disabledColor: c.textFaint.withValues(alpha: 0.35),
    );
    return Semantics(
      label: tx.optionNofM(current + 1, total),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          arrow(Icons.chevron_left_rounded, onPrevious, tx.previousOption),
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == current ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color:
                    i == current ? c.text : c.textFaint.withValues(alpha: 0.35),
                borderRadius: rr(3),
              ),
            ),
          arrow(Icons.chevron_right_rounded, onNext, tx.nextOption),
        ],
      ),
    );
  }
}

/// One option, told (docs/prioridades-visuales.md, section 4):
/// 1. what it gains, with the comparison inside — the headline, the first
///    thing read;
/// 2. what it costs, after "pero"; the lines you take and when the first
///    bus you can catch passes;
/// 3. the rest, small: when you arrive, how long, how much walking, where
///    you board.
/// Each block keeps its height on every card, so swiping compares them where
/// they stand; the story is as tall as the longest card needs.
/// How tall the story (headline and cost, one under the other) is on the
/// longest card of the trip.
class _StoryLines {
  final double lines;

  /// The headline's letter, for every card of the trip: the style's title
  /// letter, a little smaller if that is what it takes for every headline
  /// to fit in two lines (the skies' serifs are wider than Rambla's).
  final TextStyle headline;

  /// Lines a headline or a cost may take: two, four with large text (cut
  /// in two at 200 % they said nothing: "sin cambiar de ó…").
  final int most;
  const _StoryLines(this.lines, this.headline, this.most);

  static TextStyle headlineStyle([double fit = 1]) {
    final s = look.title(
      const TextStyle(
        fontSize: 19.5,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    );
    return fit == 1 ? s : s.copyWith(fontSize: s.fontSize! * fit);
  }

  static const costStyle = TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
  static const _costLine = 20.0;

  /// A headline line: its letter's size times its line height, plus the
  /// same slack the cost has.
  static double _lineOf(TextStyle s) =>
      (s.fontSize! * s.height! + 1.7).ceilToDouble();

  double height(double scale) => lines * scale;

  static _StoryLines of(
    BuildContext context,
    List<OptionStory> stories,
    double width,
  ) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    int count(String? text, TextStyle style) {
      if (text == null || text.isEmpty) return 0;
      final p = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: width);
      final n = p.computeLineMetrics().length;
      p.dispose();
      return n;
    }

    // Down to 80 % of the style's size, in small steps, until every headline
    // fits in two lines (below that it would no longer read as a title; the
    // card then cuts it, as Rambla always did).
    final most = largeText(context) ? 4 : 2;
    var fit = 1.0;
    var headline = headlineStyle();
    while (fit > 0.81 &&
        stories.any((s) => count(s.headline, headline) > most)) {
      fit -= 0.04;
      headline = headlineStyle(fit);
    }
    final line = _lineOf(headline);
    var tallest = line;
    for (final s in stories) {
      final h =
          count(s.headline, headline).clamp(1, most) * line +
          count(s.cost, costStyle).clamp(0, most) * _costLine;
      if (h > tallest) tallest = h;
    }
    return _StoryLines(tallest, headline, most);
  }
}

class _CardOption extends StatelessWidget {
  final TripOption option;
  final OptionStory story;
  final double scale;
  final _StoryLines lines;
  const _CardOption(
    this.option, {
    required this.story,
    required this.scale,
    required this.lines,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final boarding = option.firstBus?.boarding;
    return Padding(
      key: ValueKey('option-${option.id}'),
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 20 * scale,
            child:
                option.recommended
                    ? const _StampRecommended()
                    : const SizedBox.shrink(),
          ),
          // The headline and, right under it, the cost; what the longest
          // card needs more stays below, not between them.
          SizedBox(
            key: ValueKey('option-${option.id}-story'),
            height: lines.height(scale),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  story.headline,
                  key: ValueKey('option-${option.id}-headline'),
                  maxLines: lines.most,
                  overflow: TextOverflow.ellipsis,
                  style: lines.headline.copyWith(color: c.text),
                ),
                if (story.cost != null)
                  Text(
                    story.cost!,
                    key: ValueKey('option-${option.id}-cost'),
                    maxLines: lines.most,
                    overflow: TextOverflow.ellipsis,
                    style: _StoryLines.costStyle.copyWith(color: c.cost),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 28 * scale,
            child: Row(
              children: [
                // When the bus passes is said whole; the badges give way
                // (they shrink a little with many legs on a narrow phone).
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: _Route(option),
                  ),
                ),
                const SizedBox(width: 10),
                _NextBus(option),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _Summary(option),
          if (boarding != null)
            Text(
              tx.boardIn(stopName(boarding.name)),
              semanticsLabel: speak(tx.boardIn(stopName(boarding.name))),
              maxLines: largeText(context) ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, color: c.textSoft),
            ),
        ],
      ),
    );
  }
}

/// The lines you take, as on the map: 🚶 › [405] › 🚶.
class _Route extends StatelessWidget {
  final TripOption option;
  const _Route(this.option);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final legs = [
      for (final l in option.legs)
        if (l is BusLeg || (l is WalkLeg && l.durationSeconds >= 60)) l,
    ];
    return Semantics(
      label: tx.barLegs(option.lines),
      excludeSemantics: true,
      child: Row(
        key: ValueKey('option-${option.id}-route'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < legs.length; i++) ...[
            if (i > 0)
              BIcon(Icons.chevron_right_rounded, size: 16, color: c.textFaint),
            switch (legs[i]) {
              final BusLeg b => BadgeLine(b.line),
              _ => BIcon(
                Icons.directions_walk_rounded,
                size: 19,
                color: c.textSoft,
              ),
            },
          ],
        ],
      ),
    );
  }
}

/// "Llegás 09:23 · 41 min · 180 m a pie": the rest, small. A long walk in
/// the caution color, with its warning glyph.
class _Summary extends StatelessWidget {
  final TripOption option;
  const _Summary(this.option);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final long = walkIsLong(option.walkMeters);
    final base = TextStyle(
      fontSize: 13.5,
      color: c.textSoft,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // The dot is a pause when read aloud, not "punto medio".
    final dot = TextSpan(
      text: ' · ',
      semanticsLabel: '. ',
      style: base.copyWith(color: c.textFaint),
    );
    return Text.rich(
      key: ValueKey('option-${option.id}-summary'),
      TextSpan(
        style: base,
        children: [
          TextSpan(text: tx.arrive(time(option.arrival))),
          dot,
          TextSpan(text: duration(option.durationSeconds)),
          if (option.walkMeters >= 50) ...[
            dot,
            if (long)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: BIcon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: c.alert,
                  ),
                ),
              ),
            TextSpan(
              text: tx.onFoot(distance(option.walkMeters)),
              style:
                  long
                      ? TextStyle(color: c.alert, fontWeight: FontWeight.w700)
                      : null,
            ),
          ],
        ],
      ),
      maxLines: largeText(context) ? 2 : 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// "✦ Recomendado": a word in green, no box.
class _StampRecommended extends StatelessWidget {
  const _StampRecommended();

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    if (look.printed) {
      // A red rubber stamp, a little crooked, its ink not quite even.
      return Align(
        alignment: Alignment.centerLeft,
        child: Transform.rotate(
          key: const ValueKey('recommended-badge'),
          angle: -0.045,
          child: Opacity(
            opacity: 0.9,
            child: Container(
              padding: const EdgeInsets.all(1.6),
              decoration: BoxDecoration(
                border: Border.all(color: c.bus, width: 1.4),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  border: Border.all(color: c.bus, width: 0.6),
                ),
                child: Text(
                  look.caps(tx.recommended),
                  semanticsLabel: tx.recommended,
                  style: look
                      .label(
                        TextStyle(
                          color: c.bus,
                          fontSize: 11.5,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                        ),
                      )
                      .copyWith(letterSpacing: 1.6),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Row(
      key: const ValueKey('recommended-badge'),
      mainAxisSize: MainAxisSize.min,
      children: [
        BIcon(Icons.auto_awesome_rounded, size: 14, color: c.live),
        const SizedBox(width: 4),
        Text(
          tx.recommended,
          style: TextStyle(
            color: c.live,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ],
    );
  }
}

class _NextBus extends StatelessWidget {
  final TripOption option;
  const _NextBus(this.option);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final first = option.firstBus;
    if (first == null) {
      return _Line(
        icon: Icons.directions_walk_rounded,
        text: tx.allOnFoot,
        color: c.textSoft,
      );
    }
    final arrival = option.nextBus;
    if (option.notice == NoticeOption.firstBusMayNotReach && arrival != null) {
      return _Line(
        icon: Icons.warning_amber_rounded,
        text: tx.passesMaybeNotArrive(first.line, arrival.minutes),
        color: c.alert,
      );
    }
    if (arrival != null && arrival.live) {
      return Row(
        key: ValueKey('option-${option.id}-live'),
        mainAxisSize: MainAxisSize.min,
        children: [
          LiveDot(color: c.live, size: 8),
          const SizedBox(width: 4),
          Text(
            look.caps(tx.passesInShort(arrival.minutes, live: true)),
            // Said in plain case, and that it is seen live (the dot says it
            // on screen).
            semanticsLabel:
                '${tx.passesInShort(arrival.minutes, live: true)}, ${tx.live}',
            maxLines: 1,
            style: look.label(
              TextStyle(
                fontSize: look.printed ? 15 : 16,
                fontWeight: FontWeight.w700,
                color: c.live,
              ),
            ),
          ),
        ],
      );
    }
    if (arrival != null) {
      return _Line(
        icon: Icons.schedule_rounded,
        text: tx.passesInShort(arrival.minutes, live: false),
        color: c.scheduled,
      );
    }
    return _Line(
      icon: Icons.schedule_rounded,
      text: tx.exitsWithoutData(time(option.exit)),
      color: c.textSoft,
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Line({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      BIcon(icon, size: 18, color: color),
      const SizedBox(width: 6),
      Text(
        look.caps(text),
        semanticsLabel: text,
        maxLines: 1,
        style: look.label(
          TextStyle(
            fontSize: look.printed ? 14 : 15,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    ],
  );
}
