// What a screen reader says instead of what the screen shows.

import 'package:bondi_uy/ui/spoken.dart';
import 'package:bondi_uy/ui/texts/texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => pinLanguage(Language.es));
  tearDown(() => pinLanguage(Language.es));

  group('speak', () {
    test('street abbreviations are said in full, with or without a dot', () {
      expect(speak('Rbla Armenia'), 'Rambla Armenia');
      expect(speak('Av. 18 de Julio'), 'Avenida 18 de Julio');
      expect(
        speak('Bv Artigas y Gral Flores'),
        'Bulevar Artigas y General Flores',
      );
      expect(
        speak('Bajá en Dr. Pablo de María'),
        'Bajá en Doctor Pablo de María',
      );
    });

    test('words that look like abbreviations but are not stay as they are', () {
      expect(speak('Plaza Independencia'), 'Plaza Independencia');
      expect(speak('Caminá hasta Ejido'), 'Caminá hasta Ejido');
      // Only at the start of a word, and only the whole word.
      expect(speak('Avenida Italia'), 'Avenida Italia');
    });

    test('"~" is "unos" and the middle dot is a pause', () {
      expect(speak('300 m · ~4 min'), '300 m. unos 4 min');
    });

    test('in English "~" is "about"', () {
      pinLanguage(Language.en);
      expect(speak('~4 min'), 'about 4 min');
    });
  });

  group('spokenEta', () {
    test('up to ten minutes it is exact: a countdown', () {
      expect(spokenEta(10, live: true), 'Llega en 10 minutos');
      expect(spokenEta(6, live: true), 'Llega en 6 minutos');
      expect(spokenEta(1, live: true), 'Llega en 1 minuto');
    });

    test('further away it rounds to fives, so it changes less often', () {
      expect(spokenEta(23, live: true), 'Llega en unos 25 minutos');
      expect(spokenEta(22, live: true), 'Llega en unos 20 minutos');
      expect(spokenEta(21, live: true), 'Llega en unos 20 minutos');
    });

    test('said once (not live), it is exact', () {
      expect(spokenEta(23, live: false, exact: true), 'Llega en 23 minutos');
    });

    test('at zero: arriving if seen live, "ya" if scheduled', () {
      expect(spokenEta(0, live: true), '¡Llegando!');
      expect(spokenEta(0, live: false), 'ya');
    });
  });
}
