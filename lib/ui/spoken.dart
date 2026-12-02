// What a screen reader says, as opposed to what the screen shows. The screen
// can be terse ("Rbla Armenia", "~5 min", "300 m · 4 min"); a voice reads
// "~" as "tilde" and "Rbla" letter by letter. These helpers turn the shown
// text into words, and keep the voice from repeating itself every second.

import 'texts/texts.dart';

/// Montevideo's street-name abbreviations, as they are said.
const _abbreviations = {
  'Rbla': 'Rambla',
  'Av': 'Avenida',
  'Avda': 'Avenida',
  'Bv': 'Bulevar',
  'Bvar': 'Bulevar',
  'Bvr': 'Bulevar',
  'Gral': 'General',
  'Dr': 'Doctor',
  'Pte': 'Presidente',
  'Ing': 'Ingeniero',
  'Cno': 'Camino',
  'Tte': 'Teniente',
  'Cnel': 'Coronel',
  'Pza': 'Plaza',
  'Sta': 'Santa',
  'Mtro': 'Maestro',
  'Prof': 'Profesor',
  'Arq': 'Arquitecto',
  'Cap': 'Capitán',
  'Mcal': 'Mariscal',
  'Pbro': 'Presbítero',
};

final _word = RegExp(r'\b([A-Z][a-z]{1,4})\.?(?=\s|$)');

/// [shown] as a voice should read it: abbreviations in full, "~" as
/// "about", the middle dots as pauses.
String speak(String shown) {
  var s = shown
      .replaceAll(' · ', '. ')
      .replaceAll('·', ',')
      .replaceAll('~', '${tx.about} ')
      .replaceAll('  ', ' ');
  s = s.replaceAllMapped(_word, (m) => _abbreviations[m[1]] ?? m[0]!);
  return s;
}

/// The bus's minutes as a voice should give them. In a live region (which
/// speaks each time its words change) they go exact from ten down, and
/// rounded to fives before that: "llega en 23 minutos, 22, 21" every minute
/// is noise; "unos 25, unos 20, … 10, 9, …, 1, llegando" is a countdown.
/// [exact]: said once, when the person reaches it (not live).
String spokenEta(int minutes, {required bool live, bool exact = false}) {
  if (minutes <= 0) return live ? tx.arriving : tx.now;
  if (exact || minutes <= 10) return tx.arrivesIn(tx.minutesSpoken(minutes));
  final rounded = (minutes / 5).round() * 5;
  return tx.arrivesAbout(tx.minutesSpoken(rounded));
}
