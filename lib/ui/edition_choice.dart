// The demo or the real app: the question the real build asks before anything
// else, and the same choice in Settings.
//
// The demo goes first and stands out: most people who install the app from
// the store to try it do not live in Montevideo, where the real app has
// nothing to show them.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contract/edition.dart';
import 'platform/storage.dart';
import 'texts/texts.dart';
import 'theme/app_theme.dart';
import 'theme/glyphs.dart';
import 'theme/look.dart';
import 'theme/sheet.dart';

const _key = 'edicion';

/// The edition chosen last time, or null.
Future<Edition?> savedEdition() async {
  final v = await readPreference(_key);
  return Edition.values.where((e) => e.name == v).firstOrNull;
}

/// Uses [e] from now on, and remembers it.
void chooseEdition(WidgetRef ref, Edition e) {
  HapticFeedback.selectionClick();
  ref.read(editionProvider.notifier).state = e;
  savePreference(_key, e.name);
}

/// Whether the app is waiting for the person to choose.
bool editionPending(WidgetRef ref) =>
    ref.watch(editionChoosableProvider) && ref.watch(editionProvider) == null;

/// The question, over the map, before the app starts (no location asked yet).
class EditionPrompt extends ConsumerWidget {
  const EditionPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final look = BondiLook.of(context);
    final t = Theme.of(context).textTheme;
    final soft = TextStyle(fontSize: 14, height: 1.35, color: c.textSoft);
    return Stack(
      key: const ValueKey('edition-prompt'),
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          dismissible: false,
          color: Colors.black.withValues(alpha: 0.45),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: true,
                  explicitChildNodes: true,
                  label: tx.editionTitle,
                  child: Sheet(
                    radio: rr(28),
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            tx.editionTitle,
                            style: look.title(
                              TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: c.text,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          key: const ValueKey('edition-demo'),
                          onPressed: () => chooseEdition(ref, Edition.demo),
                          icon: const BIcon(Icons.play_arrow_rounded),
                          label: Text(
                            look.caps(tx.editionDemo),
                            semanticsLabel: tx.editionDemo,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(tx.editionDemoDetail, style: soft),
                        ),
                        const SizedBox(height: 18),
                        OutlinedButton(
                          key: const ValueKey('edition-real'),
                          onPressed: () => chooseEdition(ref, Edition.real),
                          child: Text(tx.editionReal),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(tx.editionRealDetail, style: soft),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          tx.editionLater,
                          textAlign: TextAlign.center,
                          style: t.bodySmall?.copyWith(color: c.textSoft),
                        ),
                      ],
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
}
