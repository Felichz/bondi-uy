// Translates the logic's notices into messages for the user.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contract/app_state.dart';
import '../contract/providers.dart';
import 'accessibility.dart';
import 'theme/app_theme.dart';
import 'texts/texts.dart';
import 'theme/glyphs.dart';

({String text, IconData icon, bool important}) textNotice(NoticeType t) =>
    switch (t) {
      NoticeType.withoutLocation => (
        text: tx.noticeWithoutLocation,
        icon: Icons.location_off,
        important: false,
      ),
      NoticeType.withoutConnection => (
        text: tx.noticeWithoutConnection,
        icon: Icons.wifi_off,
        important: false,
      ),
      NoticeType.errorPlanning => (
        text: tx.noticeErrorPlanning,
        icon: Icons.error_outline,
        important: false,
      ),
      NoticeType.errorSuggestions => (
        text: tx.noticeErrorSuggestions,
        icon: Icons.search_off,
        important: false,
      ),
      NoticeType.errorStop => (
        text: tx.noticeErrorStop,
        icon: Icons.error_outline,
        important: false,
      ),
      NoticeType.missingDestination => (
        text: tx.noticeMissingDestination,
        icon: Icons.flag,
        important: false,
      ),
      NoticeType.getOffAtNext => (
        text: tx.noticeGetOff,
        icon: Icons.notifications_active,
        important: true,
      ),
      NoticeType.busArriving => (
        text: tx.noticeBusArriving,
        icon: Icons.directions_bus,
        important: true,
      ),
    };

class NoticeListener extends ConsumerStatefulWidget {
  const NoticeListener({super.key});

  @override
  ConsumerState<NoticeListener> createState() => _NoticeListenerState();
}

class _NoticeListenerState extends ConsumerState<NoticeListener> {
  /// The early "get off in N stops" already given, one per bus leg.
  final _warned = <String>{};

  void _show({
    required String key,
    required String text,
    required IconData icon,
    required bool important,
    int pulses = 0,
  }) {
    if (important && pulses > 0 && ref.read(a11yProvider).vibrate) {
      _buzz(pulses);
    }
    final bus = BondiColors.of(context).bus;
    final ink = important ? BondiColors.onFill(bus) : null;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: ValueKey(key),
        backgroundColor: important ? bus : null,
        // An important one stays until the person closes it or the trip
        // moves on (the step change hides it): on a moving bus, with the
        // phone in hand or in a pocket, 8 seconds went by unseen
        // (WCAG 2.2.1). The others are short, and never the only place
        // something is said.
        duration:
            important
                ? const Duration(minutes: 30)
                : const Duration(seconds: 6),
        action:
            important
                ? SnackBarAction(
                  label: tx.understood,
                  textColor: ink,
                  onPressed: () {},
                )
                : null,
        content: Row(
          children: [
            BIcon(icon, color: ink ?? Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: ink,
                  fontSize: important ? 18 : 16,
                  fontWeight: important ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Notice?>(appStateProvider.select((s) => s.notice), (
      before,
      notice,
    ) {
      if (notice == null || notice.id == before?.id) return;
      final a = textNotice(notice.type);
      _show(
        key: 'notice-${notice.type.name}',
        text: a.text,
        icon: a.icon,
        important: a.important,
        pulses: switch (notice.type) {
          NoticeType.getOffAtNext => 3,
          NoticeType.busArriving => 2,
          _ => 0,
        },
      );
      ref.read(appActionsProvider).dismissNotice(notice.id);
    });
    // The earlier warning to get off, if the person asked for one (2 or 3
    // stops before theirs): time to stand up and reach the door. The one
    // for the next stop comes from the logic, always.
    ref.listen<(String, int)?>(
      appStateProvider.select((s) {
        final f = s.phase;
        if (f is! TripPhase || f.status != TripStatus.inProgress) return null;
        final t = f.currentLeg;
        final left = f.progress.stopsLeft;
        if (t is! BusLeg || left == null) return null;
        return (t.id, left);
      }),
      (_, now) {
        if (now == null) return;
        final (leg, left) = now;
        final n = ref.read(a11yProvider).warnStops;
        // stopsLeft counts the stops before yours: 1 left is "in 2 stops".
        // Within the chosen distance, once; not at the last one, which
        // the logic says ("Get off at the next stop"). A jump of several
        // stops at once (a late report) still gives it, with the true
        // count.
        final inStops = left + 1;
        if (n < 2 || left < 1 || inStops > n || !_warned.add(leg)) return;
        _show(
          key: 'notice-getOffIn',
          text: tx.noticeGetOffIn(inStops),
          icon: Icons.notifications_active,
          important: true,
          pulses: 1,
        );
      },
    );
    return const SizedBox.shrink();
  }
}

/// A pattern you can tell apart without looking: one pulse for "your stop
/// is coming up", two for "your bus is coming", three for "get off at the
/// next one". A single tap of the phone (what HapticFeedback gives) is easy
/// to miss on a moving bus.
Future<void> _buzz(int pulses) async {
  for (var i = 0; i < pulses; i++) {
    if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 260));
    await HapticFeedback.vibrate();
    await HapticFeedback.heavyImpact();
  }
}
