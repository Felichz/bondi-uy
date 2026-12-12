// Settings, from the ⚙ (on the home screen and above the options): what the
// recommendation favors, accessibility, the app's style and its light, the
// language. All of
// it is kept on the phone. Nothing here closes the sheet: each choice changes
// the app behind it at once, so the person sees what they chose. Holding a
// style down fades the sheet away and shows the app in it until released.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contract/app_state.dart';
import '../contract/edition.dart';
import '../contract/providers.dart';
import 'accessibility.dart';
import 'edition_choice.dart';
import 'platform/storage.dart';
import 'texts/language_preference.dart';
import 'texts/texts.dart';
import 'theme/app_theme.dart';
import 'theme/glyphs.dart';
import 'theme/look.dart';
import 'theme/sky.dart';
import 'theme/theme_preference.dart';
import 'ui_status.dart';

const preferenceKey = 'preferencia-viaje';

void unawaitedSave(TripPreference p) => savePreference(preferenceKey, p.name);

/// The settings sheet is open (the home screen draws its scrim, which fades
/// with the sheet while a style is held down).
final settingsOpenProvider = StateProvider<bool>((_) => false);

Future<void> showSettings(BuildContext context, WidgetRef ref) async {
  // The container, not [ref]: choosing a style rebuilds the screen that
  // opened the sheet, and its ref goes with it.
  final container = ProviderScope.containerOf(context, listen: false);
  container.read(settingsOpenProvider.notifier).state = true;
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // The sheet draws its own background and the home screen its scrim,
      // so both can fade while a style is previewed.
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: Colors.transparent,
      // Some map stays in sight above it: a tap there closes it.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      builder: (_) => const _Settings(),
    );
  } finally {
    container.read(skinPreviewProvider.notifier).state = null;
    container.read(settingsOpenProvider.notifier).state = false;
  }
}

/// The dimming behind the settings sheet; gone while a style is previewed.
class SettingsScrim extends ConsumerWidget {
  const SettingsScrim({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown =
        ref.watch(settingsOpenProvider) &&
        ref.watch(skinPreviewProvider) == null;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: const ColoredBox(color: Color(0x52000000)),
      ),
    );
  }
}

/// The style families, light on the left and dark on the right.
const _families = [
  Skin.atardecer,
  Skin.bruma,
  Skin.pocitos,
  Skin.jacaranda,
  Skin.lluvia,
  Skin.rambla,
  Skin.boleto,
];

class _Settings extends ConsumerWidget {
  const _Settings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched: the sheet follows the style and the mode while it is open.
    final chosen = ref.watch(skinProvider);
    ref.watch(preferenceThemeProvider);
    final previewing = ref.watch(skinPreviewProvider) != null;
    // The texts are global: a new language rebuilds the whole content (the
    // scroll stays where it was).
    final language = ref.watch(languageProvider);
    final c = BondiColors.of(context);
    final l = BondiLook.of(context);
    final soft = TextStyle(fontSize: 13.5, height: 1.3, color: c.textSoft);
    Widget label(String text) => Text(
      l.caps(text),
      semanticsLabel: text,
      style: l.label(
        TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: c.textSoft,
        ),
      ),
    );
    // Sections are headings: a screen reader can jump between them.
    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Semantics(header: true, headingLevel: 2, child: label(text)),
    );
    return AnimatedOpacity(
      key: const ValueKey('settings-sheet'),
      opacity: previewing ? 0 : 1,
      duration: const Duration(milliseconds: 180),
      child: Material(
        color: c.sheetSolid,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(l.radius(28)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: KeyedSubtree(
              key: ValueKey(language),
              child: Column(
                key: const ValueKey('settings'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The handle.
                  Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 12),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: c.textFaint.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // A way out that is not a drag or a tap on the map behind
                  // (WCAG 2.5.7), and the first thing a screen reader finds.
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          headingLevel: 1,
                          child: Text(
                            tx.settingsTitle,
                            style: l.title(
                              TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: c.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('settings-close'),
                        tooltip: tx.close,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: BIcon(Icons.close_rounded, color: c.textSoft),
                      ),
                    ],
                  ),
                  section(tx.preferenceTitle),
                  const _Preference(TripPreference.walkLess),
                  const SizedBox(height: 10),
                  const _Preference(TripPreference.arriveSooner),
                  // Before the styles, which are long: someone who needs
                  // larger text should not scroll past fourteen cards to
                  // find it.
                  section(tx.settingsA11y),
                  const _A11y(),
                  section(tx.settingsStyle),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                    // Holding a style down is a way to look; a screen reader
                    // has nothing to see there, and each style says its
                    // name and light.
                    child: ExcludeSemantics(
                      child: Text(tx.skinPreviewHint, style: soft),
                    ),
                  ),
                  // "Cielo": Rambla, light by day and dark at night.
                  const _SkinChoice(Skin.cielo, null),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    // Read on each card instead ("Atardecer, claro").
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          Expanded(child: label(_capitalized(tx.themeLight))),
                          const SizedBox(width: 12),
                          Expanded(child: label(_capitalized(tx.themeDark))),
                        ],
                      ),
                    ),
                  ),
                  for (final f in _families)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _SkinChoice(f, Brightness.light)),
                          const SizedBox(width: 12),
                          Expanded(child: _SkinChoice(f, Brightness.dark)),
                        ],
                      ),
                    ),
                  // "Cielo" brings its own light; the rest follow this.
                  if (chosen != Skin.cielo) ...[
                    section(tx.settingsMode),
                    const _Mode(),
                  ],
                  section(tx.settingsLanguage),
                  const _Languages(),
                  if (ref.watch(editionChoosableProvider)) ...[
                    section(tx.settingsEdition),
                    _Segments<Edition>(
                      keyPrefix: 'edition',
                      values: Edition.values,
                      chosen: ref.watch(editionProvider) ?? Edition.real,
                      id: (e) => e.name,
                      name:
                          (e) => switch (e) {
                            Edition.demo => 'Demo',
                            Edition.real => tx.editionRealShort,
                          },
                      onChoose: (e) {
                        if (e == ref.read(editionProvider)) return;
                        // The app starts over as the other one: the sheet
                        // closes first.
                        Navigator.of(context).maybePop();
                        chooseEdition(ref, e);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A large choice with a rim; filled ink rim when chosen.
ShapeBorder _rim(BondiColors c, bool on, double radius) =>
    RoundedRectangleBorder(
      borderRadius: rr(radius),
      side: BorderSide(
        color: on ? c.action : c.text.withValues(alpha: 0.18),
        width: on ? 2 : 1.2,
      ),
    );

class _Preference extends ConsumerWidget {
  final TripPreference p;
  const _Preference(this.p);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final now = ref.watch(appStateProvider.select((s) => s.preference));
    final on = p == now;
    final shape = _rim(c, on, 18);
    final (icon, title, text) = switch (p) {
      TripPreference.walkLess => (
        Icons.directions_walk_rounded,
        tx.preferWalkLess,
        tx.preferWalkLessDetail,
      ),
      TripPreference.arriveSooner => (
        Icons.bolt_rounded,
        tx.preferArriveSooner,
        tx.preferArriveSoonerDetail,
      ),
    };
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: c.layer,
        shape: shape,
        child: InkWell(
          key: ValueKey('preference-${p.name}'),
          customBorder: shape,
          onTap: () {
            HapticFeedback.selectionClick();
            // A new ranking starts on its recommended option.
            if (p != now) {
              ref.read(optionFocusedProvider.notifier).state = null;
            }
            ref.read(appActionsProvider).choosePreference(p);
            unawaitedSave(p);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(
              children: [
                BIcon(icon, size: 26, color: c.text),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: look.title(
                          TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        text,
                        style: TextStyle(fontSize: 14, color: c.textSoft),
                      ),
                    ],
                  ),
                ),
                BIcon(
                  on
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: on ? c.text : c.textFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A style in one light ([light] null: "Cielo", whose light goes by the
/// hour): a small sample drawn in it (whatever the current style is), its
/// name and what it is like. A tap chooses it; holding it down shows the app
/// in it until released.
class _SkinChoice extends ConsumerWidget {
  final Skin skin;
  final Brightness? light;
  const _SkinChoice(this.skin, this.light);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final mode = ref.watch(preferenceThemeProvider);
    final current = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final on =
        ref.watch(skinProvider) == skin && (light == null || light == current);
    final shape = _rim(c, on, 18);
    final id = light == Brightness.dark ? '${skin.name}-dark' : skin.name;
    final name = tx.skinName(id);
    final detail = tx.skinDetail(id);
    // "Cielo" shows the sky it would draw right now.
    final (shown, shownLight) =
        skin == Skin.cielo ? ref.watch(skyNowProvider) : (skin, light!);
    final preview = ref.read(skinPreviewProvider.notifier);
    void choose() {
      HapticFeedback.selectionClick();
      ref.read(skinProvider.notifier).choose(skin);
      if (light != null) {
        ref
            .read(preferenceThemeProvider.notifier)
            .choose(
              light == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
            );
      }
    }

    return Semantics(
      selected: on,
      button: true,
      label:
          light == null
              ? '$name. $detail'
              : '$name, ${light == Brightness.dark ? tx.themeDark : tx.themeLight}. $detail',
      // The card's own tap is excluded with its words: given here, or a
      // screen reader could not choose it. The held preview is a way to
      // look, so it is left to the finger.
      onTap: choose,
      excludeSemantics: true,
      child: GestureDetector(
        onLongPressStart: (_) {
          HapticFeedback.mediumImpact();
          preview.state = (skin, light);
        },
        onLongPressEnd: (_) => preview.state = null,
        onLongPressCancel: () => preview.state = null,
        child: Material(
          color: c.layer,
          shape: shape,
          child: InkWell(
            key: ValueKey(light == null ? 'skin-${skin.name}' : 'skin-$id'),
            customBorder: shape,
            onTap: choose,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Sample(shown, shownLight),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    style: BondiLook.forSkin(shown).title(
                      TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.25,
                      color: c.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's language: Español or English (each in its own language).
class _Languages extends ConsumerWidget {
  const _Languages();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final now = ref.watch(languageProvider);
    return Row(
      children: [
        for (final (i, (language, name))
            in const [
              (Language.es, 'Español'),
              (Language.en, 'English'),
            ].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Builder(
              builder: (context) {
                final on = language == now;
                final shape = _rim(c, on, 14);
                return Semantics(
                  selected: on,
                  button: true,
                  child: Material(
                    color: on ? c.action : c.layer,
                    shape: shape,
                    child: InkWell(
                      key: ValueKey('language-${language.name}'),
                      customBorder: shape,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(languageProvider.notifier).choose(language);
                      },
                      child: SizedBox(
                        height: 48,
                        child: Center(
                          child: Text(
                            look.caps(name),
                            semanticsLabel: name,
                            style: look.label(
                              TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: on ? c.overAction : c.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// A tiny option card in [skin]'s own colors, letters and shapes (drawn
/// explicitly: the app around it may be in the other style).
class _Sample extends StatelessWidget {
  final Skin skin;
  final Brightness brightness;
  const _Sample(this.skin, this.brightness);

  @override
  Widget build(BuildContext context) =>
  // A drawing of a card at a set size: its letters are part of the
  // picture (the style's name and description below follow the
  // system size).
  MediaQuery.withNoTextScaling(child: Builder(builder: _draw));

  Widget _draw(BuildContext context) {
    final l = BondiLook.forSkin(skin);
    final c = BondiColors.forSkin(skin, brightness);
    final printed = l.printed;
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
      decoration: BoxDecoration(
        color: c.bus,
        borderRadius: BorderRadius.circular(printed ? 2 : 6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 13,
            child: CustomPaint(
              painter: _Icon(
                Icons.directions_bus_rounded,
                skin,
                BondiColors.onFill(c.bus),
              ),
            ),
          ),
          const SizedBox(width: 2),
          Text(
            'D11',
            style: TextStyle(
              fontFamily: printed ? l.figures : null,
              fontSize: 11.5,
              height: 1.1,
              fontWeight: printed ? FontWeight.w600 : FontWeight.w800,
              color: BondiColors.onFill(c.bus),
            ),
          ),
        ],
      ),
    );
    // The sample's own letters: the text around it is in the current style.
    final theme = themeBondi(brightness, skin);
    final sky = Sky.of(skin, brightness);
    final card = DefaultTextStyle(
      style: theme.textTheme.bodyMedium!,
      child: Container(
        height: sky == null ? 84 : 70,
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          10,
          sky == null ? 9 : 6,
          10,
          sky == null ? 9 : 6,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.sheetAbove, c.sheetBelow],
          ),
          borderRadius: BorderRadius.circular(printed ? 3 : 14),
          border:
              printed
                  ? Border.all(color: c.borderShadow, width: 1)
                  : Border.all(color: c.layerBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: c.shadowNear,
              blurRadius: printed ? 0.8 : 6,
              offset: Offset(0, printed ? 1.5 : 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // The "recommended" mark of each style.
            printed
                ? Transform.rotate(
                  angle: -0.05,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      border: Border.all(color: c.bus, width: 1),
                    ),
                    child: Text(
                      l.caps(tx.recommended),
                      semanticsLabel: tx.recommended,
                      style: TextStyle(
                        fontFamily: l.display,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: c.bus,
                      ),
                    ),
                  ),
                )
                : Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, size: 10, color: c.live),
                    const SizedBox(width: 3),
                    Text(
                      tx.recommended,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: c.live,
                      ),
                    ),
                  ],
                ),
            Text(
              tx.edgeArrivesFirst,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: l.title(
                TextStyle(
                  fontSize: printed ? 15 : 14.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  color: c.text,
                ),
              ),
            ),
            badge,
          ],
        ),
      ),
    );
    if (sky == null) return ExcludeSemantics(child: card);
    // A sky: the little card under its band.
    return ExcludeSemantics(
      child: Container(
        height: 84,
        padding: const EdgeInsets.fromLTRB(7, 10, 7, 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [sky.top, sky.middle, sky.bottom],
          ),
        ),
        child: card,
      ),
    );
  }
}

class _Icon extends CustomPainter {
  final IconData icon;
  final Skin skin;
  final Color color;
  const _Icon(this.icon, this.skin, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    if (paintGlyphFor(canvas, icon, skin, center, size.width, color)) return;
    final i = iconForSkin(icon, skin);
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(i.codePoint),
        style: TextStyle(
          fontFamily: i.fontFamily,
          fontSize: size.width,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_Icon o) =>
      o.icon != icon || o.skin != skin || o.color != color;
}

/// Light or dark: automatic (the phone's), light, dark.
class _Mode extends ConsumerWidget {
  const _Mode();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final now = ref.watch(preferenceThemeProvider);
    return Row(
      children: [
        for (final (i, (mode, icon, name))
            in [
              (
                ThemeMode.system,
                Icons.brightness_auto_rounded,
                tx.themeAutomatic,
              ),
              (ThemeMode.light, Icons.light_mode_rounded, tx.themeLight),
              (ThemeMode.dark, Icons.dark_mode_rounded, tx.themeDark),
            ].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Builder(
              builder: (context) {
                final on = mode == now;
                final shape = _rim(c, on, 14);
                return Semantics(
                  selected: on,
                  button: true,
                  child: Material(
                    color: on ? c.action : c.layer,
                    shape: shape,
                    child: InkWell(
                      key: ValueKey('mode-${mode.name}'),
                      customBorder: shape,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(preferenceThemeProvider.notifier).choose(mode);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            BIcon(
                              icon,
                              size: 20,
                              color: on ? c.overAction : c.text,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              look.caps(_capitalized(name)),
                              semanticsLabel: _capitalized(name),
                              style: look.label(
                                TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: on ? c.overAction : c.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

String _capitalized(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Accessibility: text size, bold, contrast, motion, and how the trip's
/// alerts reach you (accessibility.dart).
class _A11y extends ConsumerWidget {
  const _A11y();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final a = ref.watch(a11yProvider);
    final set = ref.read(a11yProvider.notifier);
    final soft = TextStyle(fontSize: 13.5, height: 1.3, color: c.textSoft);
    return Column(
      key: const ValueKey('settings-a11y'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(tx.a11yIntro, style: soft),
        ),
        _Caption(tx.a11yTextSize, tx.a11yTextSizeDetail),
        _Segments<TextSize>(
          keyPrefix: 'a11y-text',
          values: TextSize.values,
          chosen: a.textSizeIn(framed: DesktopFrame.of(context)),
          id: (s) => s.name,
          name:
              (s) => switch (s) {
                TextSize.phone => tx.a11yTextPhone,
                TextSize.large => tx.a11yTextLarge,
                TextSize.larger => tx.a11yTextLarger,
              },
          onChoose: set.textSize,
        ),
        const SizedBox(height: 12),
        _Toggle(
          id: 'a11y-bold',
          title: tx.a11yBold,
          detail: tx.a11yBoldDetail,
          on: a.bold,
          onChange: set.bold,
        ),
        _Toggle(
          id: 'a11y-contrast',
          title: tx.a11yContrast,
          detail: tx.a11yContrastDetail,
          on: a.highContrast,
          onChange: set.highContrast,
        ),
        _Toggle(
          id: 'a11y-motion',
          title: tx.a11yMotion,
          detail: tx.a11yMotionDetail,
          on: a.reduceMotion,
          onChange: set.reduceMotion,
        ),
        _Toggle(
          id: 'a11y-vibrate',
          title: tx.a11yVibrate,
          detail: tx.a11yVibrateDetail,
          on: a.vibrate,
          onChange: set.vibrate,
        ),
        const SizedBox(height: 4),
        _Caption(tx.a11yWarn, tx.a11yWarnDetail),
        _Segments<int>(
          keyPrefix: 'a11y-warn',
          values: const [1, 2, 3],
          chosen: a.warnStops,
          id: (n) => '$n',
          name: tx.stopsBefore,
          onChoose: set.warnStops,
        ),
      ],
    );
  }
}

/// A setting's name and what it does, above its choices.
class _Caption extends StatelessWidget {
  final String title;
  final String detail;
  const _Caption(this.title, this.detail);

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: c.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            style: TextStyle(fontSize: 13.5, height: 1.3, color: c.textSoft),
          ),
        ],
      ),
    );
  }
}

/// One choice among a few, side by side; each says if it is the chosen one.
class _Segments<T> extends StatelessWidget {
  final String keyPrefix;
  final List<T> values;
  final T chosen;
  final String Function(T) id;
  final String Function(T) name;
  final ValueChanged<T> onChoose;
  const _Segments({
    required this.keyPrefix,
    required this.values,
    required this.chosen,
    required this.id,
    required this.name,
    required this.onChoose,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    // All as tall as the tallest (a name on two lines with large text).
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, v) in values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Builder(
                builder: (context) {
                  final on = v == chosen;
                  final shape = _rim(c, on, 14);
                  void choose() {
                    HapticFeedback.selectionClick();
                    onChoose(v);
                  }

                  return Semantics(
                    selected: on,
                    button: true,
                    inMutuallyExclusiveGroup: true,
                    label: name(v),
                    onTap: choose,
                    excludeSemantics: true,
                    child: Material(
                      color: on ? c.action : c.layer,
                      shape: shape,
                      child: InkWell(
                        key: ValueKey('$keyPrefix-${id(v)}'),
                        customBorder: shape,
                        onTap: choose,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 52),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            child: Center(
                              child: Text(
                                name(v),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: on ? c.overAction : c.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A setting that is on or off: the whole row toggles it, and a screen
/// reader hears its name, what it does and whether it is on.
class _Toggle extends StatelessWidget {
  final String id;
  final String title;
  final String detail;
  final bool on;
  final ValueChanged<bool> onChange;
  const _Toggle({
    required this.id,
    required this.title,
    required this.detail,
    required this.on,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    final shape = _rim(c, on, 16);
    void flip() {
      HapticFeedback.selectionClick();
      onChange(!on);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        toggled: on,
        label: '$title. $detail',
        onTap: flip,
        excludeSemantics: true,
        child: Material(
          color: c.layer,
          shape: shape,
          child: InkWell(
            key: ValueKey(id),
            customBorder: shape,
            onTap: flip,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.3,
                            color: c.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: on,
                    onChanged: (_) => flip(),
                    activeTrackColor: c.action,
                    thumbColor: WidgetStatePropertyAll(
                      on ? c.overAction : c.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
