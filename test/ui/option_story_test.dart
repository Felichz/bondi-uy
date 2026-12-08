// The story of each option (docs/prioridades-visuales.md, section 7): line 1
// what it gains with the comparison inside, line 2 what it costs after
// "pero". Cases built from the real trips recorded on the local OTP.

import 'package:bondi_uy/contract/app_state.dart';
import 'package:bondi_uy/ui/options/option_story.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:flutter_test/flutter_test.dart';

const _c = Coordinate(-34.9, -56.16);

/// An option arriving at [hhmm] (Montevideo time) with [buses] buses and
/// [walk] meters on foot.
TripOption _o(
  String id,
  String hhmm, {
  int buses = 1,
  int walk = 400,
  bool recommended = false,
}) {
  final [h, m] = hhmm.split(':').map(int.parse).toList();
  // Montevideo is UTC-3.
  final arrival = DateTime.utc(2026, 11, 30, h + 3, m);
  Stop stop(String s) => Stop(id: s, name: s, coordinate: _c);
  return TripOption(
    id: id,
    durationSeconds: 1800,
    exit: arrival.subtract(const Duration(minutes: 30)),
    arrival: arrival,
    walkMeters: walk,
    transfers: buses == 0 ? 0 : buses - 1,
    recommended: recommended,
    legs: [
      WalkLeg(
        id: '${id}w',
        geometry: [_c, _c],
        distanceMeters: walk,
        durationSeconds: 300,
      ),
      for (var i = 0; i < buses; i++) ...[
        WaitLeg(
          id: '${id}e$i',
          stop: stop('$id$i'),
          line: 'L$i',
          waitScheduledSeconds: 60,
        ),
        BusLeg(
          id: '${id}b$i',
          line: 'L$i',
          boarding: stop('$id$i'),
          alighting: stop('$id${i}x'),
          stopsIntermediate: const [],
          geometry: [_c, _c],
          distanceMeters: 2000,
          durationSeconds: 600,
        ),
      ],
    ],
  );
}

/// The story as read, with normal spaces (numbers and units are joined by
/// non-breaking ones).
String _read(OptionStory s) => s.toString().replaceAll(' ', ' ');

void main() {
  setUp(() => pinLanguage(Language.es));
  tearDown(() => pinLanguage(Language.es));

  // Malvín -> Facultad de Ingeniería.
  final i405 = _o('405', '08:49', walk: 1359, recommended: true);
  final i427405 = _o('427+405', '08:55', buses: 2, walk: 261);
  final i427 = _o('427', '09:00', walk: 1257);
  final ingenieria = [i405, i427405, i427];

  test('the one that walks less says by how much, and what it costs', () {
    expect(
      _read(storyOf(i427405, ingenieria)),
      'Caminás 260 m en lugar de 1,4 km / '
      'pero cambiás de ómnibus una vez y llegás 6 min más tarde (08:55)',
    );
  });

  test('the recommended one says what it is best at, and its weak point', () {
    expect(
      _read(storyOf(i405, ingenieria)),
      'Es la que llega primero: 08:49, sin cambiar de ómnibus / '
      'pero caminás 1,4 km',
    );
  });

  test('in a hurry, time comes first among the costs', () {
    expect(
      _read(
        storyOf(i427405, ingenieria, preference: TripPreference.arriveSooner),
      ),
      'Caminás 260 m en lugar de 1,4 km / '
      'pero llegás 6 min más tarde (08:55) y cambiás de ómnibus una vez',
    );
  });

  // Colón -> Hospital de Clínicas: the direct 329 recommended for someone
  // who walks slowly; the 148 + 546 arrives ten minutes earlier.
  final c329 = _o('329', '09:23', walk: 183, recommended: true);
  final c148 = _o('148+546', '09:13', buses: 2, walk: 266);
  final c130 = _o('130+546', '09:20', buses: 2, walk: 475);
  final clinicas = [c329, c148, c130];

  test('the faster one with a transfer', () {
    expect(
      _read(storyOf(c148, clinicas)),
      'Llegás 10 min antes: 09:13 / pero cambiás de ómnibus una vez',
    );
  });

  test('the recommended one admits there is a faster one', () {
    expect(
      _read(storyOf(c329, clinicas)),
      'Es la que menos caminás: 180 m, sin cambiar de ómnibus / '
      'pero hay una que llega 10 min antes',
    );
  });

  test('a direct one against a recommended one with a transfer', () {
    final rec = _o('148+546', '09:13', buses: 2, walk: 266, recommended: true);
    final direct = _o('329', '09:23', walk: 183);
    expect(
      _read(storyOf(direct, [rec, direct])),
      'Un solo ómnibus, sin cambiar / pero llegás 10 min más tarde (09:23)',
    );
  });

  test('what is the same in every option is not said', () {
    // Malvín -> Plaza Independencia: all direct.
    final d11 = _o('D11', '08:40', walk: 899, recommended: true);
    final d1 = _o('D1', '08:45', walk: 581);
    expect(
      _read(storyOf(d1, [d11, d1])),
      'Caminás 580 m en lugar de 900 m / pero llegás 5 min más tarde (08:45)',
    );
    expect(_read(storyOf(d11, [d11, d1])), 'Es la que llega primero: 08:40');
  });

  test('the recommended one gives the price of the card that walks less', () {
    // Malvín -> Plaza Independencia, in a hurry: the D11 arrives first and
    // walks 900 m; the D1 has the "Caminar menos" button.
    final d11 = _o('D11', '08:57', walk: 899, recommended: true);
    final d1 = _o(
      'D1',
      '09:02',
      walk: 581,
    ).withEdges(const [OptionEdge.lessWalking]);
    expect(
      _read(storyOf(d11, [d11, d1], preference: TripPreference.arriveSooner)),
      'Es la que llega primero: 08:57 / '
      'pero hay una donde caminás 580 m y llega 5 min más tarde',
    );
    // Without a button for it, nothing to point at.
    final plain = _o('D1', '09:02', walk: 581);
    expect(_read(storyOf(d11, [d11, plain])), 'Es la que llega primero: 08:57');
  });

  // Seen on a phone (bondiuy.medanolabs.com, to Plaza Independencia): the
  // second card read "You arrive at 13:59 / but you arrive 14 min later
  // (13:59)". It walked a little less than the recommended one (not enough
  // to say) and arrived later, so it gained nothing and wasn't beaten on
  // every count either. Every option is a card, one swipe away, so line 1
  // says the news plainly.
  test('an option that gains nothing says its cost in line 1', () {
    final rec = _o('rec', '13:45', walk: 600, recommended: true);
    final later = _o('104', '13:59', walk: 530);
    expect(
      _read(storyOf(later, [rec, later])),
      'Llegás 14 min más tarde: 13:59',
    );
    pinLanguage(Language.en);
    expect(
      _read(storyOf(later, [rec, later])),
      'You arrive 14 min later: 13:59',
    );
    // Two costs: the first is line 1, the other stays in line 2.
    pinLanguage(Language.es);
    final worse = _o('x', '13:59', buses: 2, walk: 560);
    expect(
      _read(
        storyOf(worse, [rec, worse], preference: TripPreference.arriveSooner),
      ),
      'Llegás 14 min más tarde: 13:59 / pero cambiás de ómnibus una vez',
    );
  });

  test('a lone option just says when you arrive', () {
    final only = _o('only', '08:40', recommended: true);
    expect(_read(storyOf(only, [only])), 'Llegás 08:40');
  });

  test('never more than two costs', () {
    final rec = _o('rec', '08:40', walk: 300, recommended: true);
    final worse = _o('x', '08:30', buses: 3, walk: 900);
    final s = storyOf(worse, [rec, worse]);
    expect(
      ' y '.allMatches(s.cost!).length,
      lessThanOrEqualTo(1),
      reason: s.cost,
    );
  });

  // Seen on a phone: behind "Ver más", a card read "Caminás 900 m en lugar
  // de 1,4 km, pero..." while the card before it arrived sooner AND walked
  // less. Each card was compared with the recommended one only. Both lines
  // speak of the card itself (naming the better one as the subject read as
  // if the card were that one).
  test('an option beaten on every count says so, and by which', () {
    final rec = _o('rec', '08:50', walk: 1400, recommended: true);
    final fast = _o('121', '08:40', walk: 400);
    final worse = _o('x', '08:44', walk: 900);
    expect(
      _read(storyOf(worse, [rec, fast, worse])),
      'Peor en todo que la del L0 / '
      'Caminás 500 m más y llegás 4 min más tarde',
    );
    // Not beaten on every count: its gain against the recommended one.
    expect(
      _read(storyOf(fast, [rec, fast, worse])),
      startsWith('Caminás 400 m en lugar de 1,4 km'),
    );
  });

  test('the least walking does not repeat its walk as a weak point', () {
    // A real plan: the least walking was still 1,3 km.
    final rec = _o('149+526', '22:17', buses: 2, walk: 1300, recommended: true);
    final direct = _o('149', '22:26', walk: 2800);
    expect(
      _read(storyOf(rec, [rec, direct])),
      'Es la que menos caminás: 1,3 km / pero cambiás de ómnibus una vez',
    );
  });

  test('line 2 stays short: a second cost only if it fits', () {
    // A real plan gave 86 characters, three lines on a phone.
    final rec = _o('rec', '08:40', buses: 2, walk: 850, recommended: true);
    final x = _o('x', '08:30', buses: 3, walk: 1000);
    final s = storyOf(x, [rec, x]);
    expect(s.cost!.length, lessThanOrEqualTo(64), reason: s.cost);
    expect(
      _read(s),
      'Llegás 10 min antes: 08:30 / pero caminás 1,0 km en lugar de 850 m',
    );
  });

  test('in English too', () {
    pinLanguage(Language.en);
    expect(
      _read(storyOf(i427405, ingenieria)),
      'You walk 260 m instead of 1.4 km / '
      'but you change bus once and you arrive 6 min later (08:55)',
    );
    expect(
      _read(storyOf(c329, clinicas)),
      'The least walking: 180 m, no changing / '
      'but another one arrives 10 min earlier',
    );
  });
}
