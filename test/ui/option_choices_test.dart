// Quick choices on the options screen: when the options win on different
// criteria, a row of choices takes the carousel to each one, and each card
// says how it compares with the recommended one. Real app, recorded plans.
//
// Colón -> Hospital de Clínicas (local OTP, Monday 8:18): for someone who
// walks slowly the 329 is recommended (direct, 183 m on foot); the 148 + 546
// arrives ten minutes earlier with a transfer. The other four gain nothing
// against the 329 and wait behind "Ver más". Saldanha -> Plaza: the D1 wins
// on everything, so it is the only card.

import 'dart:convert';
import 'dart:io';

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/plan_format.dart';
import 'package:bondi_uy/ui/formats.dart';
import 'package:bondi_uy/ui/options/option_story.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:bondi_uy/ui/theme/app_theme.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:bondi_uy/ui/ui_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _colon = Coordinate(-34.8040, -56.2240);

class _ColonClinicas implements TripPlanner {
  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) async => interpretPlanOtp(
    jsonDecode(File('test/fixtures/otp_plan_colon.json').readAsStringSync())
        as Map<String, dynamic>,
  );
}

/// Only the 526 + 109: it walks 1.2 km (the other options of the fixture stay
/// under a kilometer, and the ranking would leave this one out).
class _OnlyLong implements TripPlanner {
  final TripPlanner real;
  _OnlyLong(this.real);

  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) async => [
    for (final v in await real.plan(
      origin: origin,
      destination: destination,
      exit: exit,
    ))
      if (v.option.lines.contains('526')) v,
  ];
}

/// Plan #9 of the 150 random ones: its options win on all three criteria,
/// so three quick choices share the row.
class _ThreeChoices implements TripPlanner {
  @override
  Future<List<PlannedTrip>> plan({
    required Coordinate origin,
    required Coordinate destination,
    required DateTime exit,
  }) async => interpretPlanOtp(
    ((jsonDecode(File('test/fixtures/otp_plans_random.json').readAsStringSync())
                as Map<String, dynamic>)['plans']
            as List)[9]['data']
        as Map<String, dynamic>,
  );
}

Future<Harness> _toOptions(
  WidgetTester tester, {
  bool saldanha = false,
  Size size = const Size(412, 892),
  Language language = Language.es,
  bool dark = false,
  String prefix = 'choices',
  Skin skin = Skin.rambla,
}) async {
  final a = await Harness.mount(
    tester,
    prefix: prefix,
    skin: skin,
    size: size,
    language: language,
    dark: dark,
    origin: saldanha ? null : _colon,
    wrapPlan: saldanha ? null : (_) => _ColonClinicas(),
  );
  await a.wait(const Duration(seconds: 1));
  await a.searchSquare();
  await a.wait(const Duration(seconds: 2));
  return a;
}

Map<OptionEdge, TripOption> _picks(Harness a) => {
  for (final o in (a.phase as OptionsPhase).options)
    for (final e in o.edges) e: o,
};

void main() {
  testWidgets('each choice takes the carousel to its option', (tester) async {
    final a = await _toOptions(tester);
    final picks = _picks(a);
    expect(picks.keys.toSet(), {
      OptionEdge.arrivesFirst,
      OptionEdge.fewerTransfers,
    });
    expect(picks[OptionEdge.arrivesFirst]!.lines, ['148', '546']);
    expect(picks[OptionEdge.fewerTransfers]!.lines, ['329']);
    expect(find.byKey(const ValueKey('option-choices')), findsOneWidget);
    expect(find.text('Llegás antes'), findsOneWidget);
    expect(find.text('Directo'), findsOneWidget);
    await a.capture('options');

    for (final MapEntry(key: edge, value: option) in picks.entries) {
      await tester.tap(find.byKey(ValueKey('choice-${edge.name}')));
      await a.wait(const Duration(milliseconds: 600));
      expect(
        a.container.read(optionFocusedProvider),
        option.id,
        reason: '${edge.name} focuses its option',
      );
      final chip = tester.getSemantics(
        find.byKey(ValueKey('choice-${edge.name}')),
      );
      expect(chip.hasFlag(SemanticsFlag.isSelected), isTrue);
      await a.capture('chose_${edge.name}');
    }
    await a.close();
  });

  // The "grandma test" for comparing (docs/prioridades-visuales.md): each
  // card first says, in words, what it gains against the recommended one,
  // then what it costs. Nothing to add up.
  testWidgets('each card tells what it gains and what it costs', (
    tester,
  ) async {
    final a = await _toOptions(tester);
    final phase = a.phase as OptionsPhase;
    final options = phase.options;
    final all = [...options, ...phase.more];
    final rec = options.firstWhere((o) => o.recommended);
    String text(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;

    // The recommended one: what it is best at, and its weak point.
    expect(rec.lines, ['329']);
    final recStory = storyOf(rec, all);
    expect(text('option-${rec.id}-headline'), recStory.headline);
    expect(recStory.headline, startsWith('Es la que menos caminás'));
    expect(text('option-${rec.id}-cost'), recStory.cost);
    expect(recStory.cost, startsWith('pero hay una que llega'));

    // The 148 + 546 arrives first, with a transfer.
    final other = options.firstWhere(
      (o) => o.edges.contains(OptionEdge.arrivesFirst),
    );
    await tester.tap(find.byKey(const ValueKey('choice-arrivesFirst')));
    await a.wait(const Duration(milliseconds: 600));
    final story = storyOf(other, all);
    expect(text('option-${other.id}-headline'), story.headline);
    expect(story.headline, startsWith('Llegás 10'));
    expect(text('option-${other.id}-cost'), 'pero cambiás de ómnibus una vez');
    await a.capture('arrives_first_card');
    await a.close();
  });

  // Something to press has to look pressable, chosen or not.
  testWidgets('the quick choices look like buttons', (tester) async {
    final a = await _toOptions(tester);
    for (final e in _picks(a).keys) {
      final f = find.byKey(ValueKey('choice-${e.name}'));
      expect(tester.getSize(f).height, greaterThanOrEqualTo(46));
      final m = tester.widget<Material>(
        find.ancestor(of: f, matching: find.byType(Material)).first,
      );
      final side = (m.shape! as RoundedRectangleBorder).side;
      expect(side.style, BorderStyle.solid, reason: '${e.name} has a rim');
      expect(side.color.a, greaterThan(0.1), reason: '${e.name} rim visible');
      expect(
        m.color,
        isNot(BondiColors.light.sheetSolid),
        reason: '${e.name} is filled, not text on the sheet',
      );
    }
    await a.close();
  });

  testWidgets('"Ver más" brings the rest, and the carousel goes to them', (
    tester,
  ) async {
    final a = await _toOptions(tester);
    var phase = a.phase as OptionsPhase;
    final before = phase.options.length;
    final more = phase.more.length;
    expect(more, greaterThan(0));
    expect(find.text(tx.seeMoreOptions(more)), findsOneWidget);
    await a.tap('options-more');
    await a.wait(const Duration(seconds: 1));
    phase = a.phase as OptionsPhase;
    expect(phase.options, hasLength(before + more));
    expect(find.byKey(const ValueKey('options-more')), findsNothing);
    expect(
      a.container.read(optionFocusedProvider),
      phase.options[before].id,
      reason: 'the first of the new ones is on screen',
    );
    await a.capture('more');
    await a.close();
  });

  testWidgets('in a hurry, the recommendation changes', (tester) async {
    final a = await _toOptions(tester);
    expect(
      (a.phase as OptionsPhase).options.firstWhere((o) => o.recommended).lines,
      ['329'],
    );
    await a.tap('options-preference');
    await a.wait(const Duration(milliseconds: 600));
    await a.capture('preference');
    await a.tap('preference-arriveSooner');
    await a.wait(const Duration(seconds: 1));
    final phase = a.phase as OptionsPhase;
    expect(phase.options.firstWhere((o) => o.recommended).lines, [
      '148',
      '546',
    ]);
    expect(
      a.container.read(optionFocusedProvider),
      phase.options.first.id,
      reason: 'the carousel starts again on the recommended one',
    );
    await a.close();
  });

  // The bus phrases used to take "5 min" already formatted, and 0 minutes
  // came as "ya": "El 427 pasa en ya". No fixture had a bus at 0 minutes on
  // the options screen, so no test saw it (a recorded web video did).
  test('a bus at zero minutes passes "ahora", never "en ya"', () {
    expect(tx.passesInShort(0, live: true), 'Pasa ahora');
    expect(tx.inApprox(0), 'Ahora (aprox.)');
    for (final s in [
      tx.passesMaybeNotArrive('427', 0),
      tx.passesInShort(0, live: false),
    ]) {
      expect(s, isNot(contains(' ya')), reason: s);
    }
  });

  test('a walk is long from a kilometer', () {
    expect(walkIsLong(990), isFalse, reason: 'still "990 m"');
    expect(walkIsLong(995), isTrue, reason: 'already "1,0 km"');
  });

  testWidgets('a long walk says so on its card, with a sign and in amber', (
    tester,
  ) async {
    final a = await Harness.mount(
      tester,
      prefix: 'long_walk',
      wrapPlan: (real) => _OnlyLong(real),
    );
    await a.wait(const Duration(seconds: 1));
    await a.searchSquare();
    await a.wait(const Duration(seconds: 2));
    final options = (a.phase as OptionsPhase).options;
    var seen = 0;
    for (var i = 0; i < options.length; i++) {
      final o = options[i];
      final summary = find.byKey(ValueKey('option-${o.id}-summary'));
      expect(summary, findsOneWidget, reason: 'option $i on screen');
      final walk = tx.onFoot(distance(o.walkMeters));
      TextSpan? span;
      tester
          .widget<RichText>(
            find.descendant(of: summary, matching: find.byType(RichText)).first,
          )
          .text
          .visitChildren((t) {
            if (t is TextSpan && t.text == walk) span = t;
            return span == null;
          });
      expect(span, isNotNull, reason: 'the summary says $walk');
      if (walkIsLong(o.walkMeters)) {
        seen++;
        expect(span!.style?.color, BondiColors.light.alert);
        expect(
          find.descendant(
            of: summary,
            matching: find.byIcon(Icons.warning_amber_rounded),
          ),
          findsOneWidget,
          reason: 'not in color alone',
        );
      } else {
        expect(span!.style?.color, isNot(BondiColors.light.alert));
      }
      if (i < options.length - 1) {
        await tester.drag(
          find.byKey(const ValueKey('options-carousel')),
          const Offset(-400, 0),
        );
        await a.wait(const Duration(milliseconds: 800));
      }
    }
    expect(seen, greaterThan(0), reason: 'the 526 + 109 is offered');
    await a.capture('long_walk_card');
    await a.close();
  });

  testWidgets('no choices when one option wins on everything', (tester) async {
    final a = await _toOptions(tester, saldanha: true);
    final phase = a.phase as OptionsPhase;
    expect(phase.options, hasLength(1), reason: 'the D1 wins on everything');
    expect(phase.more, isNotEmpty, reason: 'the rest, behind "Ver más"');
    expect(_picks(a), isEmpty);
    expect(find.byKey(const ValueKey('option-choices')), findsNothing);
    await a.close();
  });

  // Seen in the Malvín -> Plaza Independencia video: room was kept for a
  // second line no card had. The text is as tall as the longest card needs,
  // and every card's text still fits whole. In every style: each one's title
  // letter has its own size (a serif sky's overflowed by 8 px when the height
  // assumed Rambla's lines; Boleto's by half a pixel, unseen).
  for (final (name, saldanha, skin) in [
    ('one card', true, Skin.rambla),
    for (final s in Skin.values)
      if (s != Skin.cielo) ('three cards, ${s.name}', false, s),
  ]) {
    testWidgets('the cards are as tall as their text ($name)', (tester) async {
      final a = await _toOptions(tester, saldanha: saldanha, skin: skin);
      final options = (a.phase as OptionsPhase).options;
      // What the longest card's story needs, and the room it has.
      var need = 0.0, room = 0.0;
      for (var i = 0; i < options.length; i++) {
        final id = options[i].id;
        var h = 0.0;
        for (final part in ['headline', 'cost']) {
          final key = find.byKey(ValueKey('option-$id-$part'));
          if (part == 'cost' && key.evaluate().isEmpty) continue;
          final p = tester.renderObject<RenderParagraph>(
            find.descendant(of: key, matching: find.byType(RichText)),
          );
          expect(p.didExceedMaxLines, isFalse, reason: '$id $part cut');
          h += p.size.height;
        }
        // The cost right under the headline, with no gap.
        final cost = find.byKey(ValueKey('option-$id-cost'));
        if (cost.evaluate().isNotEmpty) {
          expect(
            tester.getTopLeft(cost).dy,
            tester
                .getBottomLeft(find.byKey(ValueKey('option-$id-headline')))
                .dy,
          );
        }
        if (h > need) need = h;
        room = tester.getSize(find.byKey(ValueKey('option-$id-story'))).height;
        if (i < options.length - 1) {
          await tester.drag(
            find.byKey(const ValueKey('options-carousel')),
            const Offset(-400, 0),
          );
          await a.wait(const Duration(milliseconds: 800));
        }
      }
      expect(room, greaterThanOrEqualTo(need), reason: 'the story fits');
      // Less than a line to spare: no empty line kept.
      expect(room - need, lessThan(15 * 1.3), reason: 'room $room, need $need');
      if (saldanha) {
        final carousel = tester.getSize(
          find.byKey(const ValueKey('options-carousel')),
        );
        expect(carousel.height, lessThan(206), reason: 'one card, shorter');
      }
      await a.close();
    });
  }

  // Seen in the Cerro -> Tres Cruces video: with three choices, "Caminás
  // menos" was shrunk to fit and hard to read. Then the icon goes above the
  // label, and the label keeps its size.
  testWidgets('three choices fit with a readable label', (tester) async {
    final a = await Harness.mount(
      tester,
      prefix: 'three_choices',
      size: const Size(360, 740),
      origin: const Coordinate(-34.810791, -56.238759),
      wrapPlan: (_) => _ThreeChoices(),
    );
    await a.wait(const Duration(seconds: 1));
    await a.searchSquare();
    await a.wait(const Duration(seconds: 2));
    expect(_picks(a).keys, hasLength(3));
    for (final e in _picks(a).keys) {
      final chip = find.byKey(ValueKey('choice-${e.name}'));
      // The label (the numbers go below it).
      final label =
          find.descendant(of: chip, matching: find.byType(Text)).first;
      expect(
        tester.getRect(label).height,
        greaterThanOrEqualTo(14),
        reason: '${e.name}: the label is not shrunk',
      );
      expect(tester.getRect(chip).right, lessThanOrEqualTo(360));
    }
    // And when the first bus passes is said whole, not cut short.
    for (final o in (a.phase as OptionsPhase).options.take(1)) {
      final eta = find.descendant(
        of: find.byKey(ValueKey('option-${o.id}')),
        matching: find.textContaining('Pasa'),
      );
      if (eta.evaluate().isEmpty) continue;
      // A Text with a spoken label sits under a Semantics: the paragraph
      // is below it.
      final t = tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: eta.first,
              matching: find.byType(RichText),
              matchRoot: true,
            )
            .first,
      );
      expect(t.didExceedMaxLines, isFalse, reason: 'the bus time is cut');
    }
    await a.capture('options');
    await a.close();
  });

  for (final (name, size, language, dark) in [
    ('small_es', const Size(360, 740), Language.es, false),
    ('small_en_dark', const Size(360, 740), Language.en, true),
  ]) {
    testWidgets('the row fits on a small phone ($name)', (tester) async {
      final a = await _toOptions(
        tester,
        size: size,
        language: language,
        dark: dark,
        prefix: 'choices_$name',
      );
      expect(tester.takeException(), isNull);
      for (final e in _picks(a).keys) {
        final r = tester.getRect(find.byKey(ValueKey('choice-${e.name}')));
        expect(r.left, greaterThanOrEqualTo(0), reason: '${e.name} on screen');
        expect(
          r.right,
          lessThanOrEqualTo(size.width),
          reason: '${e.name} on screen',
        );
      }
      await a.capture('options');
      await a.close();
    });
  }
}
