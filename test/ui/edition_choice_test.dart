// The real build asks first whether to try the demo or use the real app, and
// starts nothing until the person answers (the real app would ask for the
// location of someone who only wanted to look).

import 'package:bondi_uy/contract/edition.dart';
import 'package:bondi_uy/contract/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('the real build asks first, and the demo is the main answer', (
    tester,
  ) async {
    final h = await Harness.mount(
      tester,
      prefix: 'edition',
      choosingEdition: true,
    );
    expect(find.byKey(const ValueKey('edition-prompt')), findsOneWidget);
    await h.capture('question');
    // The demo is the filled button, the real app the outlined one.
    expect(
      tester.widget(find.byKey(const ValueKey('edition-demo'))),
      isA<FilledButton>(),
    );
    expect(
      tester.widget(find.byKey(const ValueKey('edition-real'))),
      isA<OutlinedButton>(),
    );
    // Nothing started behind the question: the stops load on start.
    expect(h.container.read(appStateProvider).stops, isEmpty);
    expect(h.container.read(appStateProvider).demo, isNull);

    await tester.tap(find.byKey(const ValueKey('edition-demo')));
    await h.wait(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('edition-prompt')), findsNothing);
    expect(h.container.read(editionProvider), Edition.demo);
    expect(h.container.read(appStateProvider).demo, isNotNull);
    expect(find.byKey(const ValueKey('demo-card')), findsOneWidget);
    expect(h.container.read(appStateProvider).stops, isNotEmpty);

    // Settings switch to the real app, which starts on its own.
    await tester.tap(find.byKey(const ValueKey('button-settings')));
    await h.wait(const Duration(seconds: 1));
    final real = find.byKey(const ValueKey('edition-real'));
    await tester.ensureVisible(real);
    await h.wait(const Duration(milliseconds: 300));
    await tester.tap(real);
    await h.wait(const Duration(seconds: 2));
    expect(h.container.read(editionProvider), Edition.real);
    expect(find.byKey(const ValueKey('edition-prompt')), findsNothing);
    expect(find.byKey(const ValueKey('settings')), findsNothing);
    expect(h.container.read(appStateProvider).demo, isNull);
    expect(find.byKey(const ValueKey('demo-card')), findsNothing);
    expect(h.container.read(appStateProvider).stops, isNotEmpty);
    await h.close();
  });
}
