// Composition root: connects the contract with the logic layer and mounts the UI.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'contract/edition.dart';
import 'logic/providers.dart';
import 'ui/app.dart';
import 'ui/edition_choice.dart';
import 'ui/perf_probe.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  startPerfProbe();
  // The edition chosen last time, read before the first frame: someone who
  // already chose does not see the question flash.
  final edition = editionChoosable() ? await savedEdition() : null;
  runApp(
    ProviderScope(
      overrides: [
        ...overridesLogic,
        editionProvider.overrideWith((_) => edition),
      ],
      child: const BondiApp(),
    ),
  );
}
