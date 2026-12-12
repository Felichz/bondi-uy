// UI texts in Spanish (Rioplatense, voseo) and English.
//
// The logic never sends text, only data. Everything that is read lives here.
// The language is chosen at the root of the app (`fijarIdioma`) and read with `tx`.

import '../../contract/traces.dart';

enum Language { es, en }

Texts _current = const SpanishTexts();

/// The texts for the current language.
Texts get tx => _current;

void pinLanguage(Language i) =>
    _current = i == Language.en ? const EnglishTexts() : const SpanishTexts();

const _nb = ' ';

abstract class Texts {
  const Texts();
  Language get language;

  // --- formats -------------------------------------------------------------
  String get underOneMin;
  String get now;
  String stops(int n);

  // --- notices ---------------------------------------------------------------
  String get noticeWithoutLocation;
  String get noticeWithoutConnection;
  String get noticeErrorPlanning;
  String get noticeErrorSuggestions;
  String get noticeErrorStop;
  String get noticeMissingDestination;
  String get noticeGetOff;
  String get noticeBusArriving;

  // --- common --------------------------------------------------------------
  String get recenterMap;
  String get seeTheBus;
  String get seeMe;
  String get seeTheWalk;
  String get chooseAPlace;
  String get myLocation;
  String get yourDestination;
  String line(String l);
  String get close;
  String get back;
  String from(String origin);

  // --- home ---------------------------------------------------------------
  String get whereAreYouGoing;
  String get seeTrips;
  String get themeAutomatic;
  String get themeLight;
  String get themeDark;
  String get locationOff;
  String get locationWithoutPermission;
  String get locationNotFound;
  String get activate;
  String stopNumber(String id);
  String get stopErrorArrivals;
  String get stopWithoutInfo;
  String stopWithoutNext(String lines);
  String get live;
  String get schedule;

  // --- search -------------------------------------------------------------
  String get fromField;
  String get swap;
  String get clear;
  String get placeNotFound;
  String placesFound(int n);
  String get errorSearchPlaces;
  String get helpSearch;
  String get demoHelpSearch;
  String get demoPlaceNotFound;

  // --- options -------------------------------------------------------------
  String get errorPlanTitle;
  String get errorPlanText;
  String get withoutTripsTitle;
  String get withoutTripsText;
  String get searchingTrip;
  String get retry;
  String get changeDestination;
  String get startTrip;
  String optionNofM(int n, int m);
  String get previousOption;
  String get nextOption;
  String boardIn(String stop);
  String get recommended;

  /// Quick choices between options that win on different criteria.
  String get chooseBy;
  String get edgeArrivesFirst;
  String get edgeDirect;
  String get edgeFewerTransfers;
  String get edgeLessWalking;

  /// "1,4 km a pie".
  String onFoot(String dist);
  String seeMoreOptions(int n);
  String get preferenceTitle;
  String get settingsTitle;
  String get settingsStyle;
  String get settingsMode;
  String get settingsLanguage;
  String get settingsA11y;
  String get a11yIntro;
  String get a11yTextSize;
  String get a11yTextPhone;
  String get a11yTextLarge;
  String get a11yTextLarger;
  String get a11yTextSizeDetail;
  String get a11yBold;
  String get a11yBoldDetail;
  String get a11yContrast;
  String get a11yContrastDetail;
  String get a11yMotion;
  String get a11yMotionDetail;
  String get a11yVibrate;
  String get a11yVibrateDetail;
  String get a11yWarn;
  String get a11yWarnDetail;
  String stopsBefore(int n);
  String noticeGetOffIn(int n);
  String get about;
  String minutesSpoken(int n);
  String arrivesAbout(String min);
  String nextStopIs(String name);
  String get understood;
  String tripTook(String time);
  String get mapExplore;
  String get mapTrip;
  String get skinPreviewHint;

  /// A style's name and what it is like, by its id (`Skin.name`).
  String skinName(String id);
  String skinDetail(String id);
  String get preferWalkLess;
  String get preferWalkLessDetail;
  String get preferArriveSooner;
  String get preferArriveSoonerDetail;

  // --- The story of each option (options/option_story.dart) ---
  String storyWalkInstead(String walk, String instead);
  String get storyDirect;
  String storyFewerChanges(int n, int instead);
  String storyEarlier(String min, String time);
  String storyArrive(String time);
  String storyLater(String min, String time);
  String recLeastWalk(String walk);
  String recFirst(String time);
  String withoutChanging(String phrase);
  String costWalkInstead(String walk, String instead);
  String costWalk(String walk);
  String costChanges(int n, int instead);
  String costLater(String min, String time);
  String costOtherEarlier(String min);
  String costOtherWalks(String distance, String? later);

  /// "pero A y B" / "but A and B".
  String but(Iterable<String> costs);
  String outdoneBy(List<String> lines);
  String outdoneCost(Iterable<String> losses);
  String outLater(String min);
  String outWalkMore(String walk);
  String get outMoreChanges;
  String choiceEarlier(String time, String? min);
  String choiceWalkLess(int meters);
  String choiceFewerChanges(int n);

  String barLegs(List<String> lines);
  String get allOnFoot;
  // The bus phrases take the minutes as a number: "in 0 min" is not a
  // duration but "now", and each language says it its own way.
  String passesMaybeNotArrive(String line, int min);
  String exitsWithoutData(String time);

  // --- trip ----------------------------------------------------------------
  String get arrivedToStop;
  String boardedOn(String line);
  String gotOffLine(String line);
  String stepNofM(int n, int m);
  String arrive(String time);
  String stop(String name);
  String get walksOnDestination;
  String get walksToTheStop;
  String walking(String time);
  String afterWait(String line);
  String verdictSpare(String min);
  String get verdictTight;
  String verdictLate(String line);
  String passesInShort(int min, {required bool live});
  String get arrivedYourBus;
  String get arriving;
  String arrivesIn(String min);
  String toDistance(String dist);
  String inApprox(int min);
  String get perSchedule;
  String get withoutDataBus;
  String wait(String line);
  String toward(String destination);
  String get waveAndBoard;
  String get liveUpper;
  String get scheduleUpper;
  String get makeSign;
  String get canVary;
  String busToDistance(String dist);
  String get getOffAtNext;
  String travelsIn(String line);
  String getOffAt(String stop);
  String get ringsTheBell;
  String missing(String stops);
  String get nextUpper;
  String missingToGetOff(String stops);
  String get alreadyArrived;
  String get alreadyAtTheStop;
  String get alreadyBoarded;
  String get alreadyGotOff;
  String get finishTrip;
  String get seeWholeTrip;
  String get finishQuestion;
  String get finishText;
  String get follow;
  String get finish;
  String get arrived;
  String get ready;

  // --- itinerary -----------------------------------------------------------
  String get yourTrip;
  String toDestinationArrive(String destination, String time);
  String walks(String dist);
  String untilDestination(String destination);
  String untilTheStop(String stop);
  String getOffSummary(String stop, String stops, String time);
  String get nowUpper;

  // --- map -----------------------------------------------------------------
  String get yourStop;
  String get youGetOff;
  String get nextStopUpper;
  String boardOn(String line);
  String changeAt(String line);
  String get getOffHere;
  String get youGetOffHere;
  String get ringsTheBellUpper;
  String inStops(String stops);
  String get yourDestinationUpper;
  String get arrivingLower;

  // --- web ------------------------------------------------------------------
  String get webMotto;
  String get webDemo;
  String get webDownload;
  String get webCode;
  String get webThemeToLight;
  String get webThemeToDark;
  String get webPlayDay;
  String get webPauseDay;
  String get webRealTime;
  String webSkyAt(String time);
  String get coreTitle;
  String get coreLayerUi;
  String get coreLayerLogic;
  String get coreLede;
  String get coreNoteDemo;
  String get coreConsole;
  String get coreTapCode;
  String get coreOpen;
  String get coreClose;
  String get coreConsoleMaximize;
  String get coreConsoleRestore;
  String get coreKeyActions;
  String get coreKeyStatus;
  String get coreKeyLocation;
  String get coreKeyBuses;
  String get coreKeyPlan;
  String get coreController;
  String get coreNavigator;
  String get coreTracker;
  String get coreRecommender;
  String coreDetail(Piece p);
  String get coreSeeCode;
  String get noticeApp;
  String get noticeAppDetail;
  String get noticeAppDownload;
  String get noticeAppClose;

  // --- demo -----------------------------------------------------------------
  String get triesOneTrip;
  String get demoExplanation;

  // The demo or the real app (edition_choice.dart).
  String get editionTitle;
  String get editionDemo;
  String get editionDemoDetail;
  String get editionReal;
  String get editionRealDetail;
  String get editionLater;
  String get settingsEdition;
  String get editionRealShort;
}

class SpanishTexts extends Texts {
  const SpanishTexts();
  @override
  Language get language => Language.es;

  @override
  String get underOneMin => 'menos de 1${_nb}min';
  @override
  String get now => 'ya';
  @override
  String stops(int n) => n == 1 ? '1${_nb}parada' : '$n${_nb}paradas';

  @override
  String get noticeWithoutLocation =>
      'No sabemos dónde estás. Activá la ubicación o elegí un punto de partida.';
  @override
  String get noticeWithoutConnection =>
      'Sin conexión. Revisá tus datos o el wifi.';
  @override
  String get noticeErrorPlanning =>
      'No pudimos calcular el viaje. Probá de nuevo en un momento.';
  @override
  String get noticeErrorSuggestions =>
      'No pudimos buscar lugares. Revisá tu conexión.';
  @override
  String get noticeErrorStop =>
      'No pudimos ver los próximos buses de esa parada.';
  @override
  String get noticeMissingDestination => 'Elegí a dónde querés ir.';
  @override
  String get noticeGetOff => '¡Bajate en la próxima parada!';
  @override
  String get noticeBusArriving =>
      '¡Tu bus está llegando! Preparate para subir.';

  @override
  String get recenterMap => 'Volver a centrar el mapa';
  @override
  String get seeTheBus => 'Ver el bus';
  @override
  String get seeMe => 'Verme a mí';
  @override
  String get seeTheWalk => 'Ver la caminata';
  @override
  String get chooseAPlace => 'Elegí un lugar';
  @override
  String get myLocation => 'Mi ubicación';
  @override
  String get yourDestination => 'Tu destino';
  @override
  String line(String l) => 'Línea $l';
  @override
  String get close => 'Cerrar';
  @override
  String get back => 'Volver';
  @override
  String from(String origin) => 'Desde $origin';

  @override
  String get whereAreYouGoing => '¿A dónde vas?';
  @override
  String get seeTrips => 'Ver viajes';
  @override
  String get themeAutomatic => 'automático';
  @override
  String get themeLight => 'claro';
  @override
  String get themeDark => 'oscuro';
  @override
  String get locationOff =>
      'Tu ubicación está apagada. Activala para saber dónde estás.';
  @override
  String get locationWithoutPermission =>
      'BondiUY necesita tu ubicación para guiarte en el viaje.';
  @override
  String get locationNotFound => 'No pudimos encontrar tu ubicación.';
  @override
  String get activate => 'Activar';
  @override
  String stopNumber(String id) => 'Parada $id';
  @override
  String get stopErrorArrivals =>
      'No pudimos ver los próximos buses. Probá de nuevo en un rato.';
  @override
  String get stopWithoutInfo => 'No hay información de buses para esta parada.';
  @override
  String stopWithoutNext(String lines) =>
      'No hay buses próximos informados.\nPasan: $lines';
  @override
  String get live => 'en vivo';
  @override
  String get schedule => 'horario';

  @override
  String get fromField => 'Desde';
  @override
  String get swap => 'Intercambiar origen y destino';
  @override
  String get clear => 'Borrar';
  @override
  String placesFound(int n) =>
      n == 1 ? '1 lugar encontrado' : '$n lugares encontrados';
  @override
  String get placeNotFound =>
      'No encontramos ese lugar en Montevideo. Probá con una calle y número, o un lugar conocido.';
  @override
  String get errorSearchPlaces =>
      'No pudimos buscar lugares. Revisá tu conexión e intentá de nuevo.';
  @override
  String get helpSearch =>
      'Escribí una dirección, una esquina o un lugar.\nPor ejemplo: "18 de Julio y Ejido".';
  @override
  String get demoHelpSearch =>
      'La demo tiene viajes grabados desde Malvín a estos lugares:';
  @override
  String get demoPlaceNotFound =>
      'La demo no busca direcciones: solo tiene viajes grabados desde Malvín a estos lugares.';

  @override
  String get errorPlanTitle => 'No pudimos calcular el viaje';
  @override
  String get errorPlanText => 'Revisá tu conexión y probá de nuevo.';
  @override
  String get withoutTripsTitle => 'No encontramos viajes en bus';
  @override
  String get withoutTripsText => 'Probá con otro destino o más tarde.';
  @override
  String get searchingTrip => 'Buscando el mejor viaje…';
  @override
  String get retry => 'Reintentar';
  @override
  String get changeDestination => 'Cambiar destino';
  @override
  String get startTrip => 'Empezar viaje';
  @override
  String optionNofM(int n, int m) => 'Opción $n de $m';
  @override
  String get previousOption => 'Opción anterior';
  @override
  String get nextOption => 'Opción siguiente';
  @override
  String boardIn(String stop) => 'Subís en $stop';
  @override
  String get recommended => 'Recomendado';
  @override
  String get chooseBy => 'Elegir por';
  @override
  String get edgeArrivesFirst => 'Llegás antes';
  @override
  String get edgeDirect => 'Directo';
  @override
  String get edgeFewerTransfers => 'Menos cambios';
  @override
  String get edgeLessWalking => 'Caminás menos';
  @override
  String seeMoreOptions(int n) => n == 1 ? 'Ver 1 más' : 'Ver $n más';
  @override
  String get preferenceTitle => '¿Qué preferís?';
  @override
  String get settingsTitle => 'Ajustes';
  @override
  String get settingsStyle => 'Estilo';
  @override
  String get settingsMode => 'Claro u oscuro';
  @override
  String get settingsLanguage => 'Idioma';
  @override
  String get settingsA11y => 'Accesibilidad';
  @override
  String get a11yIntro =>
      'Se suma a lo que ya tengas en los ajustes del teléfono: lo que pide el teléfono se mantiene.';
  @override
  String get a11yTextSize => 'Tamaño del texto';
  @override
  String get a11yTextPhone => 'Como el teléfono';
  @override
  String get a11yTextLarge => 'Grande';
  @override
  String get a11yTextLarger => 'Más grande';
  @override
  String get a11yTextSizeDetail =>
      'Sobre el tamaño del teléfono, hasta el doble del normal.';
  @override
  String get a11yBold => 'Texto en negrita';
  @override
  String get a11yBoldDetail =>
      'Letras más gruesas, más fáciles de leer al sol.';
  @override
  String get a11yContrast => 'Contraste alto';
  @override
  String get a11yContrastDetail =>
      'Textos más oscuros o más claros sobre su fondo: 7 a 1 en vez de 4,5 a 1.';
  @override
  String get a11yMotion => 'Reducir movimiento';
  @override
  String get a11yMotionDetail =>
      'El mapa salta en vez de deslizarse, y nada late ni flota.';
  @override
  String get a11yVibrate => 'Vibrar con los avisos';
  @override
  String get a11yVibrateDetail =>
      'Dos pulsos cuando llega tu bus, tres cuando te toca bajar.';
  @override
  String get a11yWarn => 'Avisarme para bajar';
  @override
  String get a11yWarnDetail =>
      'Con más paradas tenés tiempo de levantarte y llegar a la puerta. El aviso de la parada anterior a la tuya sale siempre.';
  @override
  String stopsBefore(int n) => n == 1 ? '1 parada antes' : '$n paradas antes';
  @override
  String noticeGetOffIn(int n) => 'Te bajás en $n paradas';
  @override
  String get about => 'unos';
  @override
  String minutesSpoken(int n) => n == 1 ? '1 minuto' : '$n minutos';
  @override
  String arrivesAbout(String min) => 'Llega en unos $min';
  @override
  String nextStopIs(String name) => 'Próxima parada: $name';
  @override
  String get understood => 'Entendido';
  @override
  String tripTook(String time) => 'El viaje llevó $time';
  @override
  String get mapExplore => 'Mapa con tu ubicación y las paradas cercanas';
  @override
  String get mapTrip => 'Mapa del recorrido. Los pasos están en la tarjeta';
  @override
  String get skinPreviewHint =>
      'Mantené apretado un estilo para ver cómo queda la app; al soltar, vuelve.';
  @override
  String skinName(String id) => switch (id) {
    'rambla' => 'Esencial',
    'rambla-dark' => 'Esencial de noche',
    'boleto' => 'Boleto',
    'boleto-dark' => 'Boleto de noche',
    'cielo' => 'Día y noche',
    'atardecer' => 'Atardecer',
    'atardecer-dark' => 'Crepúsculo',
    'bruma' => 'Bruma',
    'bruma-dark' => 'Madrugada',
    'pocitos' => 'Verano',
    'pocitos-dark' => 'Noche',
    'jacaranda' => 'Jacarandá',
    'jacaranda-dark' => 'Jacarandá de noche',
    'lluvia' => 'Lluvia',
    'lluvia-dark' => 'Tormenta',
    _ => id,
  };

  @override
  String skinDetail(String id) => switch (id) {
    'rambla' => 'Blanco y liviano, el de siempre',
    'rambla-dark' => 'Grafito, el de siempre de noche',
    'boleto' => 'Papel y tinta, como el boleto de antes',
    'boleto-dark' => 'El boleto bajo un farol',
    'cielo' => 'Esencial: claro de 7 a 19, oscuro de noche',
    'atardecer' => 'La ciudad cuando cae el sol',
    'atardecer-dark' => 'Lo último de luz, ya sin sol',
    'bruma' => 'Niebla de mañana sobre la ciudad',
    'bruma-dark' => 'La ciudad antes de que amanezca',
    'pocitos' => 'Mediodía de verano',
    'pocitos-dark' => 'Verano, después de las diez',
    'jacaranda' => 'Calles en flor, a fines de la primavera',
    'jacaranda-dark' => 'Calles en flor, de noche',
    'lluvia' => 'Una tarde gris de invierno',
    'lluvia-dark' => 'Lluvia fuerte de noche',
    _ => '',
  };
  @override
  String get preferWalkLess => 'Caminar poco';
  @override
  String get preferWalkLessDetail =>
      'Menos cuadras y menos cambios de ómnibus, aunque tarde un poco más';
  @override
  String get preferArriveSooner => 'Llegar antes';
  @override
  String get preferArriveSoonerDetail =>
      'Lo más rápido, aunque camine más o cambie de ómnibus';
  @override
  String storyWalkInstead(String walk, String instead) =>
      'Caminás $walk en lugar de $instead';
  @override
  String get storyDirect => 'Un solo ómnibus, sin cambiar';
  @override
  String storyFewerChanges(int n, int instead) =>
      'Cambiás de ómnibus ${_times(n)} en lugar de ${_times(instead)}';
  @override
  String storyEarlier(String min, String time) => 'Llegás $min antes: $time';
  @override
  String storyArrive(String time) => 'Llegás $time';
  @override
  String storyLater(String min, String time) => 'Llegás $min más tarde: $time';
  @override
  String recLeastWalk(String walk) => 'Es la que menos caminás: $walk';
  @override
  String recFirst(String time) => 'Es la que llega primero: $time';
  @override
  String withoutChanging(String phrase) => '$phrase, sin cambiar de ómnibus';
  @override
  String costWalkInstead(String walk, String instead) =>
      'caminás $walk en lugar de $instead';
  @override
  String costWalk(String walk) => 'caminás $walk';
  @override
  String costChanges(int n, int instead) =>
      instead == 0
          ? 'cambiás de ómnibus ${_times(n)}'
          : 'cambiás de ómnibus ${_times(n)} en lugar de ${_times(instead)}';
  @override
  String costLater(String min, String time) => 'llegás $min más tarde ($time)';
  @override
  String costOtherEarlier(String min) => 'hay una que llega $min antes';
  @override
  String costOtherWalks(String distance, String? later) =>
      later == null
          ? 'hay una donde caminás $distance'
          : 'hay una donde caminás $distance y llega $later más tarde';
  @override
  String but(Iterable<String> costs) => 'pero ${costs.join(' y ')}';
  @override
  String outdoneBy(List<String> lines) =>
      'Peor en todo que ${lines.isEmpty ? 'ir a pie' : 'la del ${lines.join(' + ')}'}';
  @override
  String outdoneCost(Iterable<String> losses) => _capital(_list(losses, 'y'));
  @override
  String outLater(String min) => 'llegás $min más tarde';
  @override
  String outWalkMore(String walk) => 'caminás $walk más';
  @override
  String get outMoreChanges => 'cambiás más veces de ómnibus';
  @override
  String choiceEarlier(String time, String? min) =>
      min == null ? time : '$time · $min menos';
  @override
  String choiceWalkLess(int meters) {
    final n = (meters / 100).round();
    return n < 1
        ? '$meters m menos'
        : '$n ${n == 1 ? 'cuadra' : 'cuadras'} menos';
  }

  @override
  String choiceFewerChanges(int n) =>
      n == 1 ? 'un cambio menos' : '$n cambios menos';

  static String _times(int n) => n == 1 ? 'una vez' : '$n veces';
  @override
  String onFoot(String dist) => '$dist a pie';
  @override
  String barLegs(List<String> lines) =>
      'Caminás, tomás ${lines.length == 1 ? 'el' : 'los'} ${lines.join(', ')} y caminás hasta el destino';
  @override
  String get allOnFoot => 'Todo el viaje a pie';
  @override
  String passesMaybeNotArrive(String line, int min) =>
      'El $line pasa ${_in(min)}: quizás no llegues';

  /// "en 5 min", or "ahora".
  static String _in(int min) => min <= 0 ? 'ahora' : 'en $min min';
  @override
  String exitsWithoutData(String time) => 'Sale $time · sin datos en vivo';

  @override
  String get arrivedToStop => 'Llegaste a la parada';
  @override
  String boardedOn(String line) => 'Subiste al $line. ¡Buen viaje!';
  @override
  String gotOffLine(String line) => 'Te bajaste del $line';
  @override
  String stepNofM(int n, int m) => 'Paso $n de $m';
  @override
  String arrive(String time) => 'Llegás $time';
  @override
  String stop(String name) => 'Parada $name';
  @override
  String get walksOnDestination => 'Caminá hasta tu destino';
  @override
  String get walksToTheStop => 'Caminá hasta la parada';
  @override
  String walking(String time) => '$time caminando';
  @override
  String afterWait(String line) => 'Después: esperá el $line';
  @override
  String verdictSpare(String min) => 'Llegás con $min de sobra';
  @override
  String get verdictTight => 'Llegás justo: apurá el paso';
  @override
  String verdictLate(String line) => 'Apurate: el $line llega antes';
  @override
  String passesInShort(int min, {required bool live}) =>
      'Pasa ${_in(min)}${live ? '' : ' (horario)'}';
  @override
  String get arrivedYourBus => '¡Llegó tu bus!';
  @override
  String get arriving => '¡Llegando!';
  @override
  String arrivesIn(String min) => 'Llega en $min';
  @override
  String toDistance(String dist) => 'a $dist';
  @override
  String inApprox(int min) => min <= 0 ? 'Ahora (aprox.)' : 'En ~$min min';
  @override
  String get perSchedule => 'según horario';
  @override
  String get withoutDataBus =>
      'Sin datos en vivo de este bus. Esperalo en la parada.';
  @override
  String wait(String line) => 'Esperá el $line';
  @override
  String toward(String destination) => 'Hacia $destination';
  @override
  String get waveAndBoard => 'Hacele seña y subí cuando pare.';
  @override
  String get liveUpper => 'EN VIVO';
  @override
  String get scheduleUpper => 'HORARIO';
  @override
  String get makeSign => 'Hacele seña cuando lo veas venir';
  @override
  String get canVary => 'Puede variar unos minutos';
  @override
  String busToDistance(String dist) => 'El bus está a $dist de tu parada';
  @override
  String get getOffAtNext => '¡Bajate en la próxima!';
  @override
  String travelsIn(String line) => 'Viajá en el $line';
  @override
  String getOffAt(String stop) => 'Bajate en $stop';
  @override
  String get ringsTheBell => 'Tocá el timbre para bajar';
  @override
  String missing(String stops) => 'Faltan $stops';
  @override
  String get nextUpper => 'PRÓXIMA';
  @override
  String missingToGetOff(String stops) => 'Faltan $stops para bajarte';
  @override
  String get alreadyArrived => 'Ya llegué';
  @override
  String get alreadyAtTheStop => 'Ya estoy en la parada';
  @override
  String get alreadyBoarded => 'Ya subí al bus';
  @override
  String get alreadyGotOff => 'Ya me bajé';
  @override
  String get finishTrip => 'Terminar viaje';
  @override
  String get seeWholeTrip => 'Ver todo el viaje';
  @override
  String get finishQuestion => '¿Terminar el viaje?';
  @override
  String get finishText =>
      'Dejamos de guiarte. Podés buscar otro viaje cuando quieras.';
  @override
  String get follow => 'Seguir';
  @override
  String get finish => 'Terminar';
  @override
  String get arrived => '¡Llegaste!';
  @override
  String get ready => 'Listo';

  @override
  String get yourTrip => 'Tu viaje';
  @override
  String toDestinationArrive(String destination, String time) =>
      'A $destination · llegás $time';
  @override
  String walks(String dist) => 'Caminá $dist';
  @override
  String untilDestination(String destination) => 'Hasta $destination';
  @override
  String untilTheStop(String stop) => 'Hasta la parada $stop';
  @override
  String getOffSummary(String stop, String stops, String time) =>
      'Bajate en $stop · $stops · $time';
  @override
  String get nowUpper => 'AHORA';

  @override
  String get yourStop => 'Tu parada';
  @override
  String get youGetOff => 'Te bajás';
  @override
  String get nextStopUpper => 'PRÓXIMA PARADA';
  @override
  String boardOn(String line) => 'Subís al $line';
  @override
  String changeAt(String line) => 'Cambiás al $line';
  @override
  String get getOffHere => '¡Bajate en esta!';
  @override
  String get youGetOffHere => 'Te bajás acá';
  @override
  String get ringsTheBellUpper => 'TOCÁ EL TIMBRE';
  @override
  String inStops(String stops) => 'en $stops';
  @override
  String get yourDestinationUpper => 'TU DESTINO';
  @override
  String get arrivingLower => 'llegando';

  @override
  String get webMotto => 'Tu viaje en bondi por Montevideo, paso a paso.';
  @override
  String get webDemo =>
      'Esto es una demo: los viajes son reales, planificados con los horarios y '
      'recorridos de la Intendencia, y grabados. Vos y los buses se mueven '
      'solos, con el tiempo acelerado.';
  @override
  String get webDownload => 'Descargar para Android';
  @override
  String get webCode => 'Código fuente';
  @override
  String get webThemeToLight => 'Modo claro';
  @override
  String get webThemeToDark => 'Modo oscuro';
  @override
  String get webPlayDay => 'Pasar el día rápido';
  @override
  String get webPauseDay => 'Pausar el día';
  @override
  String get webRealTime => 'Volver a la hora real';
  @override
  String webSkyAt(String time) => 'Son las $time';
  @override
  String get coreTitle => 'Por dentro';
  @override
  String get coreLayerUi => 'CAPA DE UI';
  @override
  String get coreLayerLogic => 'CAPA DE LÓGICA';
  @override
  String get coreLede =>
      'Dos capas unidas por una API, la App API. La UI solo lee el estado y le '
      'pide cosas a la lógica; la lógica decide sin saber de pantallas y habla '
      'con el mundo por puertos. Cada pulso es una llamada que la app está '
      'haciendo ahora.';
  @override
  String get coreNoteDemo =>
      'En la demo, los puertos responden con viajes grabados y un mundo '
      'simulado; en el teléfono, con un planificador que corre en la app, la '
      'API de la Intendencia y el GPS.';
  @override
  String get coreConsole => 'Llamadas en vivo';
  @override
  String get coreTapCode => 'Tocá para ver el código';
  @override
  String get coreOpen => 'Ver por dentro';
  @override
  String get coreClose => 'Cerrar';
  @override
  String get coreConsoleMaximize => 'Maximizar';
  @override
  String get coreConsoleRestore => 'Restaurar';
  @override
  String get coreKeyActions => 'Acciones';
  @override
  String get coreKeyStatus => 'Estado';
  @override
  String get coreKeyLocation => 'Ubicación';
  @override
  String get coreKeyBuses => 'Buses';
  @override
  String get coreKeyPlan => 'Planificación';
  @override
  String get coreController => 'decide y publica el estado';
  @override
  String get coreNavigator => 'en qué paso vas, con cada lectura';
  @override
  String get coreTracker => 'qué bus viene y por dónde';
  @override
  String get coreRecommender => 'ordena y elige la opción';
  @override
  String coreDetail(Piece p) => switch (p) {
    Piece.interfaceValue =>
      'La frontera entre la UI y la lógica: la UI llama acciones y lee el '
          'estado, y nada más.',
    Piece.controller =>
      'Implementa las acciones, coordina las piezas del núcleo y los puertos, '
          'y publica un AppState nuevo con cada cambio.',
    Piece.navigator =>
      'Con cada lectura del GPS decide en qué paso del viaje estás y cuánto '
          'falta.',
    Piece.tracker =>
      'Entre los buses que llegan a la parada elige el tuyo y lo sigue hasta '
          'que subís.',
    Piece.recommender => 'Ordena los itinerarios y marca el recomendado.',
    Piece.location =>
      'Puerto de ubicación: en el teléfono, el GPS; en la demo, un usuario '
          'simulado.',
    Piece.arrivals =>
      'Puerto de llegadas: la API de transporte de la Intendencia de '
          'Montevideo; en la demo, buses simulados con horario.',
    Piece.planner =>
      'Puerto de planificación: en el teléfono, un planificador RAPTOR dentro '
          'de la app, con los horarios y las calles de Montevideo; en la demo, '
          'viajes grabados.',
    Piece.catalog =>
      'Puerto de la red: las paradas y los recorridos GTFS que vienen con la '
          'app.',
    Piece.places => 'Puerto de búsqueda: sugiere lugares mientras escribís.',
  };
  @override
  String get coreSeeCode => 'Clic para ver el código';
  @override
  String get noticeApp => 'BondiUY para Android';
  @override
  String get noticeAppDetail => 'La misma demo, instalada en tu teléfono.';
  @override
  String get noticeAppDownload => 'Descargar';
  @override
  String get noticeAppClose => 'Cerrar';

  @override
  String get triesOneTrip => 'Probá un viaje';
  @override
  String get demoExplanation =>
      'Viajes reales en bus por Montevideo, grabados. Vos y los buses se mueven solos.';

  @override
  String get editionTitle => '¿Cómo querés usar BondiUY?';
  @override
  String get editionDemo => 'Probar la demo';
  @override
  String get editionDemoDetail =>
      'Viajes reales en bus por Montevideo, grabados. Funciona desde cualquier lugar, sin GPS.';
  @override
  String get editionReal => 'Usar la app en Montevideo';
  @override
  String get editionRealDetail => 'Usa tu ubicación y los buses en vivo.';
  @override
  String get editionLater => 'Podés cambiarlo cuando quieras en Ajustes.';
  @override
  String get settingsEdition => 'Demo o app real';
  @override
  String get editionRealShort => 'App real';
}

class EnglishTexts extends Texts {
  const EnglishTexts();
  @override
  Language get language => Language.en;

  @override
  String get underOneMin => 'under 1${_nb}min';
  @override
  String get now => 'now';
  @override
  String stops(int n) => n == 1 ? '1${_nb}stop' : '$n${_nb}stops';

  @override
  String get noticeWithoutLocation =>
      'We don’t know where you are. Turn on location or pick a starting point.';
  @override
  String get noticeWithoutConnection =>
      'No connection. Check your data or wifi.';
  @override
  String get noticeErrorPlanning =>
      'We couldn’t plan the trip. Try again in a moment.';
  @override
  String get noticeErrorSuggestions =>
      'We couldn’t search places. Check your connection.';
  @override
  String get noticeErrorStop => 'We couldn’t get the next buses for that stop.';
  @override
  String get noticeMissingDestination => 'Choose where you want to go.';
  @override
  String get noticeGetOff => 'Get off at the next stop!';
  @override
  String get noticeBusArriving => 'Your bus is coming! Get ready to board.';

  @override
  String get recenterMap => 'Recenter the map';
  @override
  String get seeTheBus => 'Show the bus';
  @override
  String get seeMe => 'Show me';
  @override
  String get seeTheWalk => 'Show the walk';
  @override
  String get chooseAPlace => 'Choose a place';
  @override
  String get myLocation => 'My location';
  @override
  String get yourDestination => 'Your destination';
  @override
  String line(String l) => 'Line $l';
  @override
  String get close => 'Close';
  @override
  String get back => 'Back';
  @override
  String from(String origin) => 'From $origin';

  @override
  String get whereAreYouGoing => 'Where to?';
  @override
  String get seeTrips => 'See trips';
  @override
  String get themeAutomatic => 'Automatic';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';
  @override
  String get locationOff =>
      'Your location is off. Turn it on so we know where you are.';
  @override
  String get locationWithoutPermission =>
      'BondiUY needs your location to guide you on the trip.';
  @override
  String get locationNotFound => 'We couldn’t find your location.';
  @override
  String get activate => 'Turn on';
  @override
  String stopNumber(String id) => 'Stop $id';
  @override
  String get stopErrorArrivals =>
      'We couldn’t get the next buses. Try again in a while.';
  @override
  String get stopWithoutInfo => 'No bus information for this stop.';
  @override
  String stopWithoutNext(String lines) =>
      'No upcoming buses reported.\nLines: $lines';
  @override
  String get live => 'live';
  @override
  String get schedule => 'scheduled';

  @override
  String get fromField => 'From';
  @override
  String get swap => 'Swap origin and destination';
  @override
  String get clear => 'Clear';
  @override
  String placesFound(int n) => n == 1 ? '1 place found' : '$n places found';
  @override
  String get placeNotFound =>
      'We couldn’t find that place in Montevideo. Try a street and number, or a well-known place.';
  @override
  String get errorSearchPlaces =>
      'We couldn’t search places. Check your connection and try again.';
  @override
  String get helpSearch =>
      'Type an address, a corner or a place.\nFor example: "18 de Julio y Ejido".';
  @override
  String get demoHelpSearch =>
      'The demo has trips recorded from Malvín to these places:';
  @override
  String get demoPlaceNotFound =>
      'The demo doesn’t search addresses: it only has trips recorded from Malvín to these places.';

  @override
  String get errorPlanTitle => 'We couldn’t plan the trip';
  @override
  String get errorPlanText => 'Check your connection and try again.';
  @override
  String get withoutTripsTitle => 'No bus trips found';
  @override
  String get withoutTripsText => 'Try another destination or later.';
  @override
  String get searchingTrip => 'Finding the best trip…';
  @override
  String get retry => 'Try again';
  @override
  String get changeDestination => 'Change destination';
  @override
  String get startTrip => 'Start trip';
  @override
  String optionNofM(int n, int m) => 'Option $n of $m';
  @override
  String get previousOption => 'Previous option';
  @override
  String get nextOption => 'Next option';
  @override
  String boardIn(String stop) => 'Board at $stop';
  @override
  String get recommended => 'Recommended';
  @override
  String get chooseBy => 'Choose by';
  @override
  String get edgeArrivesFirst => 'Arrive sooner';
  @override
  String get edgeDirect => 'Direct';
  @override
  String get edgeFewerTransfers => 'Fewer transfers';
  @override
  String get edgeLessWalking => 'Walk less';
  @override
  String seeMoreOptions(int n) => '$n more';
  @override
  String get preferenceTitle => 'What do you prefer?';
  @override
  String get settingsTitle => 'Settings';
  @override
  String get settingsStyle => 'Style';
  @override
  String get settingsMode => 'Light or dark';
  @override
  String get settingsLanguage => 'Language';
  @override
  String get settingsA11y => 'Accessibility';
  @override
  String get a11yIntro =>
      'Adds to what your phone’s settings already do: what the phone asks for stays.';
  @override
  String get a11yTextSize => 'Text size';
  @override
  String get a11yTextPhone => 'As the phone';
  @override
  String get a11yTextLarge => 'Large';
  @override
  String get a11yTextLarger => 'Larger';
  @override
  String get a11yTextSizeDetail =>
      'On top of the phone’s size, up to twice the normal one.';
  @override
  String get a11yBold => 'Bold text';
  @override
  String get a11yBoldDetail => 'Thicker letters, easier to read in the sun.';
  @override
  String get a11yContrast => 'High contrast';
  @override
  String get a11yContrastDetail =>
      'Darker or lighter text against its background: 7 to 1 instead of 4.5 to 1.';
  @override
  String get a11yMotion => 'Reduce motion';
  @override
  String get a11yMotionDetail =>
      'The map jumps instead of gliding, and nothing pulses or floats.';
  @override
  String get a11yVibrate => 'Vibrate with alerts';
  @override
  String get a11yVibrateDetail =>
      'Two pulses when your bus comes, three when it’s time to get off.';
  @override
  String get a11yWarn => 'Warn me before my stop';
  @override
  String get a11yWarnDetail =>
      'More stops give you time to stand up and reach the door. The alert one stop before yours always comes.';
  @override
  String stopsBefore(int n) => n == 1 ? '1 stop before' : '$n stops before';
  @override
  String noticeGetOffIn(int n) => 'Your stop is in $n stops';
  @override
  String get about => 'about';
  @override
  String minutesSpoken(int n) => n == 1 ? '1 minute' : '$n minutes';
  @override
  String arrivesAbout(String min) => 'Arrives in about $min';
  @override
  String nextStopIs(String name) => 'Next stop: $name';
  @override
  String get understood => 'Got it';
  @override
  String tripTook(String time) => 'The trip took $time';
  @override
  String get mapExplore => 'Map with your location and the stops nearby';
  @override
  String get mapTrip => 'Map of the route. The steps are on the card';
  @override
  String get skinPreviewHint =>
      'Hold a style down to see the app in it; let go to come back.';
  @override
  String skinName(String id) => switch (id) {
    'rambla' => 'Essential',
    'rambla-dark' => 'Essential at night',
    'boleto' => 'Ticket',
    'boleto-dark' => 'Ticket at night',
    'cielo' => 'Day and night',
    'atardecer' => 'Sunset',
    'atardecer-dark' => 'Dusk',
    'bruma' => 'Mist',
    'bruma-dark' => 'Before dawn',
    'pocitos' => 'Summer',
    'pocitos-dark' => 'Night',
    'jacaranda' => 'Jacaranda',
    'jacaranda-dark' => 'Jacaranda at night',
    'lluvia' => 'Rain',
    'lluvia-dark' => 'Storm',
    _ => id,
  };

  @override
  String skinDetail(String id) => switch (id) {
    'rambla' => 'White and light, the usual one',
    'rambla-dark' => 'Graphite, the usual one at night',
    'boleto' => 'Paper and ink, like the old bus ticket',
    'boleto-dark' => 'The ticket under a street lamp',
    'cielo' => 'Essential: light from 7 am to 7 pm, dark at night',
    'atardecer' => 'The city as the sun goes down',
    'atardecer-dark' => 'The last light, after the sun',
    'bruma' => 'Morning fog over the city',
    'bruma-dark' => 'The city before sunrise',
    'pocitos' => 'A summer noon',
    'pocitos-dark' => 'Summer, after ten',
    'jacaranda' => 'Streets in bloom, late in spring',
    'jacaranda-dark' => 'Streets in bloom, at night',
    'lluvia' => 'A grey winter afternoon',
    'lluvia-dark' => 'Heavy rain at night',
    _ => '',
  };
  @override
  String get preferWalkLess => 'Walk little';
  @override
  String get preferWalkLessDetail =>
      'Fewer blocks and fewer bus changes, even if it takes a bit longer';
  @override
  String get preferArriveSooner => 'Arrive sooner';
  @override
  String get preferArriveSoonerDetail =>
      'The fastest, even if it means more walking or changing bus';
  @override
  String storyWalkInstead(String walk, String instead) =>
      'You walk $walk instead of $instead';
  @override
  String get storyDirect => 'One bus, no changing';
  @override
  String storyFewerChanges(int n, int instead) =>
      'You change bus ${_times(n)} instead of ${_times(instead)}';
  @override
  String storyEarlier(String min, String time) =>
      'You arrive $min earlier: $time';
  @override
  String storyArrive(String time) => 'You arrive at $time';
  @override
  String storyLater(String min, String time) =>
      'You arrive $min later: $time';
  @override
  String recLeastWalk(String walk) => 'The least walking: $walk';
  @override
  String recFirst(String time) => 'The first to arrive: $time';
  @override
  String withoutChanging(String phrase) => '$phrase, no changing';
  @override
  String costWalkInstead(String walk, String instead) =>
      'you walk $walk instead of $instead';
  @override
  String costWalk(String walk) => 'you walk $walk';
  @override
  String costChanges(int n, int instead) =>
      instead == 0
          ? 'you change bus ${_times(n)}'
          : 'you change bus ${_times(n)} instead of ${_times(instead)}';
  @override
  String costLater(String min, String time) => 'you arrive $min later ($time)';
  @override
  String costOtherEarlier(String min) => 'another one arrives $min earlier';
  @override
  String costOtherWalks(String distance, String? later) =>
      later == null
          ? 'another one walks $distance'
          : 'another one walks $distance and arrives $later later';
  @override
  String but(Iterable<String> costs) => 'but ${costs.join(' and ')}';
  @override
  String outdoneBy(List<String> lines) =>
      'Worse in every way than ${lines.isEmpty ? 'walking' : 'the ${lines.join(' + ')}'}';
  @override
  String outdoneCost(Iterable<String> losses) => _capital(_list(losses, 'and'));
  @override
  String outLater(String min) => 'you arrive $min later';
  @override
  String outWalkMore(String walk) => 'you walk $walk more';
  @override
  String get outMoreChanges => 'you change bus more times';
  @override
  String choiceEarlier(String time, String? min) =>
      min == null ? time : '$time · $min sooner';
  @override
  String choiceWalkLess(int meters) {
    final n = (meters / 100).round();
    return n < 1 ? '$meters m less' : '$n ${n == 1 ? 'block' : 'blocks'} less';
  }

  @override
  String choiceFewerChanges(int n) =>
      n == 1 ? 'one change fewer' : '$n changes fewer';

  static String _times(int n) => switch (n) {
    1 => 'once',
    2 => 'twice',
    _ => '$n times',
  };
  @override
  String onFoot(String dist) => '$dist walking';
  @override
  String barLegs(List<String> lines) =>
      'Walk, take ${lines.join(', ')} and walk to your destination';
  @override
  String get allOnFoot => 'Walk the whole way';
  @override
  String passesMaybeNotArrive(String line, int min) =>
      'The $line comes ${_in(min)}: you may not make it';

  /// "in 5 min", or "now".
  static String _in(int min) => min <= 0 ? 'now' : 'in $min min';
  @override
  String exitsWithoutData(String time) => 'Leaves $time · no live data';

  @override
  String get arrivedToStop => 'You’re at the stop';
  @override
  String boardedOn(String line) => 'You’re on the $line. Enjoy the ride!';
  @override
  String gotOffLine(String line) => 'You got off the $line';
  @override
  String stepNofM(int n, int m) => 'Step $n of $m';
  @override
  String arrive(String time) => 'Arrive $time';
  @override
  String stop(String name) => 'Stop $name';
  @override
  String get walksOnDestination => 'Walk to your destination';
  @override
  String get walksToTheStop => 'Walk to the stop';
  @override
  String walking(String time) => '$time walking';
  @override
  String afterWait(String line) => 'Then: wait for the $line';
  @override
  String verdictSpare(String min) => 'You make it with $min to spare';
  @override
  String get verdictTight => 'Just in time: pick up the pace';
  @override
  String verdictLate(String line) => 'Hurry: the $line gets there first';
  @override
  String passesInShort(int min, {required bool live}) =>
      'Comes ${_in(min)}${live ? '' : ' (scheduled)'}';
  @override
  String get arrivedYourBus => 'Your bus is here!';
  @override
  String get arriving => 'Arriving!';
  @override
  String arrivesIn(String min) => 'Arrives in $min';
  @override
  String toDistance(String dist) => '$dist away';
  @override
  String inApprox(int min) => min <= 0 ? 'Now (approx.)' : 'In ~$min min';
  @override
  String get perSchedule => 'per schedule';
  @override
  String get withoutDataBus =>
      'No live data for this bus. Wait for it at the stop.';
  @override
  String wait(String line) => 'Wait for the $line';
  @override
  String toward(String destination) => 'To $destination';
  @override
  String get waveAndBoard => 'Wave it down and board when it stops.';
  @override
  String get liveUpper => 'LIVE';
  @override
  String get scheduleUpper => 'SCHEDULED';
  @override
  String get makeSign => 'Wave when you see it coming';
  @override
  String get canVary => 'May vary by a few minutes';
  @override
  String busToDistance(String dist) => 'The bus is $dist from your stop';
  @override
  String get getOffAtNext => 'Get off at the next stop!';
  @override
  String travelsIn(String line) => 'Ride the $line';
  @override
  String getOffAt(String stop) => 'Get off at $stop';
  @override
  String get ringsTheBell => 'Ring the bell to get off';
  @override
  String missing(String stops) => '$stops to go';
  @override
  String get nextUpper => 'NEXT';
  @override
  String missingToGetOff(String stops) => '$stops until you get off';
  @override
  String get alreadyArrived => 'I’m here';
  @override
  String get alreadyAtTheStop => 'I’m at the stop';
  @override
  String get alreadyBoarded => 'I’m on the bus';
  @override
  String get alreadyGotOff => 'I got off';
  @override
  String get finishTrip => 'End trip';
  @override
  String get seeWholeTrip => 'See the whole trip';
  @override
  String get finishQuestion => 'End the trip?';
  @override
  String get finishText =>
      'We’ll stop guiding you. You can look for another trip any time.';
  @override
  String get follow => 'Keep going';
  @override
  String get finish => 'End';
  @override
  String get arrived => 'You made it!';
  @override
  String get ready => 'Done';

  @override
  String get yourTrip => 'Your trip';
  @override
  String toDestinationArrive(String destination, String time) =>
      'To $destination · arrive $time';
  @override
  String walks(String dist) => 'Walk $dist';
  @override
  String untilDestination(String destination) => 'To $destination';
  @override
  String untilTheStop(String stop) => 'To the stop $stop';
  @override
  String getOffSummary(String stop, String stops, String time) =>
      'Get off at $stop · $stops · $time';
  @override
  String get nowUpper => 'NOW';

  @override
  String get yourStop => 'Your stop';
  @override
  String get youGetOff => 'You get off';
  @override
  String get nextStopUpper => 'NEXT STOP';
  @override
  String boardOn(String line) => 'Board the $line';
  @override
  String changeAt(String line) => 'Change to the $line';
  @override
  String get getOffHere => 'Get off here!';
  @override
  String get youGetOffHere => 'You get off here';
  @override
  String get ringsTheBellUpper => 'RING THE BELL';
  @override
  String inStops(String stops) => 'in $stops';
  @override
  String get yourDestinationUpper => 'YOUR DESTINATION';
  @override
  String get arrivingLower => 'arriving';

  @override
  String get webMotto => 'Your bus trip across Montevideo, step by step.';
  @override
  String get webDemo =>
      'This is a demo: the trips are real, planned with the city’s bus '
      'schedules and routes, and recorded. You and the buses move on their '
      'own, with time sped up.';
  @override
  String get webDownload => 'Download for Android';
  @override
  String get webCode => 'Source code';
  @override
  String get webThemeToLight => 'Light mode';
  @override
  String get webThemeToDark => 'Dark mode';
  @override
  String get webPlayDay => 'Play the day, fast';
  @override
  String get webPauseDay => 'Pause the day';
  @override
  String get webRealTime => 'Back to the real time';
  @override
  String webSkyAt(String time) => 'It is $time';
  @override
  String get coreTitle => 'Inside';
  @override
  String get coreLayerUi => 'UI LAYER';
  @override
  String get coreLayerLogic => 'LOGIC LAYER';
  @override
  String get coreLede =>
      'Two layers joined by an API, the App API. The UI only reads the state and '
      'asks the logic for things; the logic decides without knowing about '
      'screens and talks to the world through ports. Each pulse is a call the '
      'app is making right now.';
  @override
  String get coreNoteDemo =>
      'In the demo, the ports answer with recorded trips and a simulated '
      'world; on the phone, with a planner that runs in the app, the city’s '
      'API and the GPS.';
  @override
  String get coreConsole => 'Live calls';
  @override
  String get coreTapCode => 'Tap to see the code';
  @override
  String get coreOpen => 'See inside';
  @override
  String get coreClose => 'Close';
  @override
  String get coreConsoleMaximize => 'Maximize';
  @override
  String get coreConsoleRestore => 'Restore';
  @override
  String get coreKeyActions => 'Actions';
  @override
  String get coreKeyStatus => 'State';
  @override
  String get coreKeyLocation => 'Location';
  @override
  String get coreKeyBuses => 'Buses';
  @override
  String get coreKeyPlan => 'Planning';
  @override
  String get coreController => 'decides and publishes the state';
  @override
  String get coreNavigator => 'which step you are on, per reading';
  @override
  String get coreTracker => 'which bus is coming, and where';
  @override
  String get coreRecommender => 'sorts and picks the option';
  @override
  String coreDetail(Piece p) => switch (p) {
    Piece.interfaceValue =>
      'The boundary between the UI and the logic: the UI calls actions and '
          'reads the state, and nothing else.',
    Piece.controller =>
      'Implements the actions, coordinates the core pieces and the ports, and '
          'publishes a new AppState on every change.',
    Piece.navigator =>
      'With every GPS reading, works out which step of the trip you are on '
          'and how far is left.',
    Piece.tracker =>
      'Picks your bus among the ones arriving at the stop and follows it '
          'until you board.',
    Piece.recommender => 'Sorts the itineraries and marks the recommended one.',
    Piece.location =>
      'Location port: the GPS on the phone; a simulated user in the demo.',
    Piece.arrivals =>
      'Arrivals port: the Montevideo city transit API; scheduled simulated '
          'buses in the demo.',
    Piece.planner =>
      'Planning port: on the phone, a RAPTOR planner inside the app, with '
          'Montevideo’s timetables and streets; recorded trips in the demo.',
    Piece.catalog =>
      'Network port: the GTFS stops and route shapes bundled with the app.',
    Piece.places => 'Search port: suggests places as you type.',
  };
  @override
  String get coreSeeCode => 'Click to see the code';
  @override
  String get noticeApp => 'BondiUY for Android';
  @override
  String get noticeAppDetail => 'The same demo, installed on your phone.';
  @override
  String get noticeAppDownload => 'Download';
  @override
  String get noticeAppClose => 'Close';

  @override
  String get triesOneTrip => 'Try a trip';
  @override
  String get demoExplanation =>
      'Real bus trips across Montevideo, recorded. You and the buses move on their own.';

  @override
  String get editionTitle => 'How do you want to use BondiUY?';
  @override
  String get editionDemo => 'Try the demo';
  @override
  String get editionDemoDetail =>
      'Real bus trips across Montevideo, recorded. Works from anywhere, no GPS needed.';
  @override
  String get editionReal => 'Use the app in Montevideo';
  @override
  String get editionRealDetail => 'Uses your location and the live buses.';
  @override
  String get editionLater => 'You can change it any time in Settings.';
  @override
  String get settingsEdition => 'Demo or real app';
  @override
  String get editionRealShort => 'Real app';
}

/// "a", "a y b", "a, b y c".
String _list(Iterable<String> items, String and) {
  final l = items.toList();
  if (l.length < 2) return l.join();
  return '${l.take(l.length - 1).join(', ')} $and ${l.last}';
}

String _capital(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
