// Accessibility, end to end: the whole trip, screen by screen, in normal and
// large text (200 %, Android 14's top) and in light and dark styles. At each
// screen: every tap target is 48 dp and has a name, text has contrast, and
// nothing overflows. On the trip, what a screen reader is told: each step as
// a heading that announces itself, the bus's minutes and the stops left as
// live regions. What a screen reader gets is also written to build/a11y/
// (the semantics tree in reading order), to read when something changes.
// docs/a11y-investigacion.md has the why.

import 'dart:io';

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/accessibility.dart';
import 'package:bondi_uy/ui/theme/app_theme.dart';
import 'package:bondi_uy/ui/theme/look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Future<List<String>> _check(
  WidgetTester tester,
  String tag,
  String name,
) async {
  final dir = Directory('build/a11y/$tag')..createSync(recursive: true);
  final lines = <String>[];
  final print = debugPrint;
  debugPrint = (m, {wrapWidth}) => lines.add(m ?? '');
  debugDumpSemanticsTree(DebugSemanticsDumpOrder.traversalOrder);
  debugPrint = print;
  final fails = <String>[];
  for (final (label, g) in [
    ('48 dp targets', androidTapTargetGuideline),
    ('named targets', labeledTapTargetGuideline),
    ('text contrast', textContrastGuideline),
  ]) {
    final e = await g.evaluate(tester);
    if (!e.passed) fails.add('$name, $label: ${e.reason}');
  }
  File(
    '${dir.path}/$name.txt',
  ).writeAsStringSync([...fails, '', ...lines].join('\n'));
  return fails;
}

/// The node a screen reader reads with [label] (a pattern), and its flags.
/// Several nodes can share a name (the settings button and the sheet's
/// title are both "Ajustes"): this takes the one with [flag].
SemanticsNode _node(WidgetTester tester, Pattern label, [SemanticsFlag? flag]) {
  final f = find.bySemanticsLabel(label);
  final nodes = [
    for (var i = 0; i < f.evaluate().length; i++) tester.getSemantics(f.at(i)),
  ];
  expect(nodes, isNotEmpty, reason: 'nothing is read as "$label"');
  return nodes.firstWhere(
    (n) => flag == null || n.hasFlag(flag),
    orElse: () => nodes.first,
  );
}

void main() {
  // The last one: the app's own settings all on (larger text over a phone
  // already at 150 %, bold, high contrast).
  const allOn = A11ySettings(
    textSize: TextSize.larger,
    bold: true,
    highContrast: true,
    reduceMotion: true,
  );
  for (final (scale, skin, dark, a11y) in [
    (1.0, Skin.rambla, false, A11ySettings.standard),
    (2.0, Skin.rambla, false, A11ySettings.standard),
    (1.0, Skin.pocitos, true, A11ySettings.standard),
    (2.0, Skin.boleto, true, A11ySettings.standard),
    (1.5, Skin.jacaranda, false, allOn),
  ]) {
    final tag =
        '${skin.name}${dark ? '_dark' : ''}_x$scale${a11y == allOn ? '_all' : ''}';
    testWidgets('the trip is accessible ($tag)', (tester) async {
      final semantics = tester.ensureSemantics();
      final overflows = <String>{};
      final previous = FlutterError.onError;
      FlutterError.onError = (d) {
        final s = d.exceptionAsString();
        if (!s.contains('overflowed')) return previous?.call(d);
        final where =
            RegExp(
              r'lib[/\][^ :]+\.dart:\d+',
            ).allMatches(d.toString()).map((m) => m[0]).toSet();
        overflows.add('${s.split('\n').first} @ $where');
      };
      addTearDown(() => FlutterError.onError = previous);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final a = await Harness.mount(
        tester,
        prefix: 'a11y_$tag',
        skin: skin,
        dark: dark,
        a11y: a11y,
      );
      final fails = <String>[];
      Future<void> check(String name) async {
        fails.addAll(await _check(tester, tag, name));
        await a.capture(name);
      }

      await a.wait(const Duration(seconds: 2));
      await check('home');
      // The map is one picture with a name; the recenter button is not
      // there while hidden.
      expect(
        _node(
          tester,
          'Mapa con tu ubicación y las paradas cercanas',
        ).hasFlag(SemanticsFlag.isImage),
        isTrue,
      );
      expect(find.bySemanticsLabel('Volver a centrar el mapa'), findsNothing);

      await a.tap('button-settings');
      await a.wait(const Duration(milliseconds: 600));
      await check('settings');
      expect(
        _node(
          tester,
          'Ajustes',
          SemanticsFlag.isHeader,
        ).hasFlag(SemanticsFlag.isHeader),
        isTrue,
      );
      await a.tap('settings-close');
      await a.wait(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('settings')), findsNothing);

      await a.tap('search-destination');
      await tester.enterText(
        find.byKey(const ValueKey('field-destination')),
        'plaza',
      );
      await a.wait(const Duration(milliseconds: 600));
      await check('search');
      // How many places came is said; each place is a button.
      expect(
        _node(
          tester,
          RegExp(r'^\d+ lugar(es)? encontrados?$'),
        ).hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );
      expect(
        _node(
          tester,
          RegExp(r'^Plaza Independencia\. '),
        ).hasFlag(SemanticsFlag.isButton),
        isTrue,
      );
      await a.tap('suggestion-plaza-independencia');
      await a.until(
        () =>
            a.phase is OptionsPhase &&
            (a.phase as OptionsPhase).status == OptionsStatus.ready,
      );
      await a.wait(const Duration(seconds: 2));
      await check('options');
      // The card is said in words: whether the time is live or from the
      // timetable, the stop's name in full, no "punto medio".
      final card = _node(tester, RegExp(r'^Recomendado')).label;
      expect(card, anyOf(contains('en vivo'), contains('(horario)')));
      expect(card, contains('Subís en Rambla'));
      expect(card, isNot(contains('·')));

      await a.tap('start-trip');
      await a.wait(const Duration(seconds: 2));
      await check('walk');
      // Each step: a heading and a live region, said whole.
      final walk = _node(tester, RegExp(r'^Paso 1 de 4\. Caminá'));
      expect(walk.hasFlag(SemanticsFlag.isHeader), isTrue);
      expect(walk.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
      // Abbreviations are said in full.
      expect(walk.label, contains('Rambla Armenia'));

      await a.untilStep(1);
      await a.wait(const Duration(seconds: 2));
      await check('wait');
      expect(
        _node(
          tester,
          RegExp(r'^Llegaste a la parada\. Paso 2 de 4\. Esperá el D1'),
        ).hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );
      expect(
        _node(
          tester,
          RegExp(r'^D1: Llega'),
        ).hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );

      await a.untilStep(2);
      await a.wait(const Duration(seconds: 2));
      await check('ride');
      expect(
        _node(
          tester,
          RegExp(r'^Faltan \d+.paradas para bajarte\. Próxima parada'),
        ).hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );

      await a.untilStep(3);
      await a.wait(const Duration(seconds: 2));
      await check('walk_end');
      await a.until(
        () =>
            a.phase is TripPhase &&
            (a.phase as TripPhase).status == TripStatus.completed,
        max: const Duration(minutes: 8),
        step: const Duration(milliseconds: 500),
      );
      await a.wait(const Duration(seconds: 1));
      await check('arrival');
      expect(
        _node(
          tester,
          '¡Llegaste! Plaza Independencia',
        ).hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );

      pinContrast(false);
      expect(fails, isEmpty, reason: fails.join('\n'));
      expect(overflows, isEmpty, reason: overflows.join('\n'));
      await a.close();
      semantics.dispose();
    });
  }
}
