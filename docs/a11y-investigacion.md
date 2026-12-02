# Accesibilidad en BondiUY: investigación

Fecha: 2 de diciembre de 2026. Investigación web, sin cambios de código.

Convención: **[E]** = evidencia (dato de una fuente citada). **[I]** = inferencia nuestra para BondiUY, no la dice la fuente.

---

## 1. Qué necesitan las personas ciegas y con baja visión en cada fase del viaje

### Evidencia de investigación

- **Azenkot et al., CHI 2011** ("Enhancing independence and safety for blind and deaf-blind public transit riders"; entrevistas a 6 personas ciegas y 7 sordociegas, y encuesta a choferes). [E] Hallazgos:
  - Encontrar la ubicación exacta de la parada fue "un desafío mayor para todos los participantes". Lo que ayudaba era saber qué hay en la parada (poste sí, refugio no) y dónde está (mitad de cuadra, junto al cordón).
  - Al llegar un ómnibus preguntaban al chofer o a otros pasajeros qué línea era; les generaba estrés que llegaran varios a la vez.
  - Para saber cuándo bajar en rutas desconocidas dependían del chofer, que a veces se olvidaba de anunciar la parada. Una participante se pasó de parada de noche, en una calle residencial sin gente, y llamó a emergencias.
  - Llevaban celular más otros aparatos y no querían cargar más dispositivos además del bastón o el perro guía.
  - Para personas sordociegas funcionó mejor una interfaz minimalista con mensajes cortos de entrada y salida.
  - El prototipo (GoBraille) daba: intersección y dirección más cercanas, llegadas en tiempo real de las paradas cercanas y datos no visuales de la parada aportados por usuarios (si tiene refugio o banco, de qué lado de la intersección está).
  - https://homes.cs.washington.edu/~borning/papers/azenkot-chi2011.pdf (DOI 10.1145/1978942.1979424)
- **StopInfo / OneBusAway, ASSETS 2014** (Campbell et al.): agregar a la app información detallada de la parada resultó útil para riders ciegos y favoreció viajes espontáneos y a lugares desconocidos (n=6). [E] https://homes.cs.washington.edu/~borning/papers/campbell-assets2014.pdf · https://www.washington.edu/news/2014/08/18/stopinfo-for-onebusaway-app-makes-buses-more-usable-for-blind-riders/
- **All_Aboard, Pundlik et al., TVST 2024** (24 personas legalmente ciegas, Boston). [E] Con Google Maps solo, los participantes quedaban en promedio a ~7 m del cartel de la parada y lo encontraron en el 52 % de los casos; con detección del cartel por cámara, a ~1,8 m y en el 91 %. El 23 % de 174 paradas relevadas estaba mapeada a más de dos largos de ómnibus de su posición real. Quedarse lejos del cartel puede hacer que el ómnibus no pare. https://pmc.ncbi.nlm.nih.gov/articles/PMC10793390
- **Guide Dogs UK, "Destination Unknown" (2014)**: el 65 % de los pasajeros ciegos o con baja visión se había pasado de parada al menos una vez en los últimos seis meses; el 97 % dijo que los anuncios audiovisuales de parada serían útiles. [E, dato viejo] https://guidedogs.org.uk/-/media/Project/GuideDogs/GuideDogsDotOrg/Files/How-you-can-help/talking-buses-campaign/1252_7603-a4-destination-unknown_v8-1.pdf
- **RNIB Cymru, "All Aboard" (2025)**, 146 personas: los anuncios de audio en el ómnibus, clave para identificar la parada correcta, no están disponibles de forma confiable y a menudo son de mala calidad. [E] https://media.rnib.org.uk/documents/RNIB_Cymru_-_All_Aboard_-_Bus_Services_report_2025.pdf

### Qué hacen las apps de referencia (fuentes de las propias empresas; no son evaluaciones independientes)

- **Moovit**: pantallas optimizadas para VoiceOver y TalkBack; "Live Directions" con avisos cuando llega el ómnibus y "Get Off" antes de la parada de destino; el aviso de bajar usa una vibración distinta y empieza unas paradas antes. [E] https://techcrunch.com/2016/03/30/moovit-expands-accessibility-features-for-blind-users · https://news.microsoft.com/transform/moovit-helps-people-disabilities-ride-transit-confidence/ · https://moovit.com/blog/moovit-wewalk-partnership
- **Google Maps**: desde 2017, navegación de transporte paso a paso; el paso siguiente queda como notificación persistente y avisa cuándo bajar o transbordar. [E] https://www.blog.google/products/maps/never-miss-your-stop-again-step-step-directions-transit-navigation/
- **Transit**: modo GO con guía de audio en cada etapa, incluido cuando se acerca la parada; dice cumplir WCAG 2.1 A/AA. [E] https://help.transitapp.com/article/98-accessibility-information · https://resources.transitapp.com/article/522-transit-and-universal-accessibility
- **BlindSquare**: en vehículo anuncia lugares adelante (por ejemplo las próximas paradas); permite seguir una parada y avisar al entrar en un radio configurable. [E] https://docs.blindsquare.com/m/31663/l/437167-using-blindsquare-in-vehicles
- **Microsoft Soundscape** (discontinuado y liberado como open source): en modo vehículo baja los avisos y deja solo hitos y paradas, para que la persona arme un mapa mental del recorrido. [E] https://news.microsoft.com/en-au/features/smart-soundscape-app-rings-all-the-right-bells-for-blind-or-low-vision-users/

### Qué implica para cada fase de BondiUY [I]

| Fase | Necesidad (con base en lo anterior) | Qué debería dar la app |
|---|---|---|
| Ir caminando a la parada | Llegar al punto exacto; el GPS se queda corto por metros | Distancia y dirección en texto ("Parada a 80 m, sobre la misma vereda, mitad de cuadra"), nombre o número de la parada, esquina de referencia. No prometer precisión que el GPS no tiene. |
| Esperar el ómnibus | Saber cuál de los que llegan es el suyo; estrés cuando llegan varios | ETA en texto leído por el lector ("D11 pasa en 6 minutos"), actualizado sin robar el foco y sin repetir cada segundo; aviso cuando está por llegar ("Llega el D11, el siguiente es el 121") con vibración propia. |
| Arriba del ómnibus | No pasarse de parada; no depender del chofer | Paradas restantes en texto, aviso anticipado (una o dos paradas antes) y aviso de bajar con vibración distinta, además de lo visual. |
| Caminar al destino | Orientarse al bajar en un lugar desconocido | Calle/esquina donde bajó y dirección y distancia al destino. |
| Siempre | Fallos de GPS o datos | Los botones manuales ("Ya estoy en la parada", "Ya subí", "Ya me bajé") como red de seguridad, accesibles y grandes. |

---

## 2. Otros grupos

- **Personas mayores.** [E] Una revisión de 2025 (JMIR Human Factors) encontró pocos estudios de personas mayores usando apps de transporte en situaciones reales; un estudio de la Universidad de Newcastle (32 personas mayores) recomienda ocultar elementos complejos o "sobre-funcionales" y advierte que la información de viaje mal presentada es un problema. El asistente europeo ASSISTANT les avisaba cuándo bajar y resultó especialmente útil en rutas desconocidas. https://humanfactors.jmir.org/2025/1/e63273/PDF · https://cordis.europa.eu/article/id/115356-bus-tram-or-train-assistant-helps-older-people-make-a-decision · https://www.scitepress.org/PublishedPapers/2016/57395/57395.pdf
- **Discapacidad cognitiva y baja alfabetización.** [E] W3C COGA ("Making Content Usable for People with Cognitive and Learning Disabilities", Nota de grupo) pide: palabras simples y frases cortas, que cada paso quede claro, instrucciones paso a paso, evitar distracciones que saquen a la persona de la tarea, evitar pérdida de datos y tiempos límite, y ayudar a evitar y corregir errores. Es guía complementaria, no requisito de WCAG. https://www.w3.org/TR/coga-usable/
  - [I] Para BondiUY: un paso por pantalla en el viaje; verbos concretos ("Caminá hasta la parada", "Subí al D11"); íconos acompañados siempre de texto; nada de cuentas regresivas que cierren pantallas solas.
- **Motricidad.** [E] WCAG 2.5.8 (AA): objetivos de al menos 24×24 px CSS, con excepciones por espaciado. Android recomienda 48×48 dp; Apple 44×44 pt. 2.5.1 pide alternativa de un solo puntero a gestos multipunto o de trayecto; 2.5.7, alternativa sin arrastre. https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html · https://support.google.com/accessibility/android/answer/7101858
  - [I] Uso con una mano parado en un ómnibus en movimiento: los botones críticos ("Empezar viaje", "Ya subí", "Ya me bajé") van abajo, al alcance del pulgar, y más grandes que el mínimo.
- **Personas sordas o con hipoacusia.** [I, derivado de WCAG 1.3.3 y del principio de multimodalidad] Ningún aviso puede ser solo sonoro: el "Tocá el timbre para bajar" tiene que ser visual (banner persistente, contraste alto) y háptico. Para personas sordociegas, mensajes cortos y vibraciones distinguibles (Azenkot 2011, arriba).
- **Daltonismo.** [E] WebAIM muestra que un mapa de subte sin color vuelve casi indistinguibles las líneas y recomienda etiquetas, estilos de línea distintos u otras señales además del color (WCAG 1.4.1). Esri recomienda combinar color con trazos punteados y diferencias de luminosidad. https://webaim.org/articles/visual/colorblind · https://www.esri.com/arcgis-blog/products/arcgis-pro/mapping/designing-maps-for-colorblind-readability
  - [I] El badge "D11" ya lleva texto, bien. En el mapa, el tramo a pie y el tramo en ómnibus se distinguen por estilo (punteado vs. continuo), no solo por color; probar los 14 temas con simulación de daltonismo.

---

## 3. WCAG 2.2 aplicada a una app nativa

**Marco.** [E] El W3C tiene "Guidance on Applying WCAG 2.2 to Mobile Applications (WCAG2Mobile)", una *Group Draft Note* del 6 de mayo de 2025, informativa (no es norma) y basada en WCAG2ICT. Varias secciones (1.4.4, 1.4.10) siguen marcadas "Work In Progress". Para software no web dice que el "píxel CSS" se interpreta como el píxel independiente del dispositivo de la plataforma, y que para 1.4.4 se recomienda escalar el texto hasta donde lo permitan los ajustes de la plataforma. https://www.w3.org/TR/wcag2mobile-22/

**EN 301 549.** [E] La cláusula 11 cubre software no web, incluidas las apps móviles. La v3.2.1 (citada en el Diario Oficial de la UE para la European Accessibility Act) se apoya en WCAG 2.1 AA; según Deque, ETSI publicó la v4.1.1 en septiembre de 2026 con WCAG 2.2 AA. Solo importa si BondiUY se ofrece en la UE; sirve como lista de control. https://www.deque.com/accessibility-compliance/en-301-549/ · https://www.w3.org/WAI/policies/european-union

| Criterio | Nivel | Qué exige | Dónde pega en BondiUY [I] |
|---|---|---|---|
| 1.1.1 Contenido no textual | A | Alternativa de texto | El mapa (canvas) y los íconos de línea/caminata |
| 1.3.1 Info y relaciones | A | Estructura expuesta (encabezados, listas) | Tarjetas de opciones como lista; títulos de pantalla como header |
| 1.3.4 Orientación | AA | No bloquear la orientación salvo que sea esencial | Si se fija vertical, justificarlo; WCAG2ICT recomienda soportar ambas |
| 1.4.1 Uso del color | A | El color no es el único medio | Colores de línea, recomendado, estado del viaje |
| 1.4.3 Contraste (mínimo) | AA | 4,5:1 texto normal, 3:1 texto grande | Los 14 temas, claro y oscuro, incluidos textos secundarios ("Pasa en 6 min") |
| 1.4.4 Cambiar tamaño de texto | AA | Hasta 200 % sin perder contenido | Escala de fuente del sistema hasta 200 % (Android 14) |
| 1.4.10 Reflow | AA | Sin scroll en dos dimensiones | Tarjetas y hoja de ajustes con fuente grande |
| 1.4.11 Contraste no textual | AA | 3:1 en componentes y gráficos necesarios | Bordes de botones, ruta en el mapa, pin de parada, foco |
| 2.2.1 Tiempo ajustable | A | Apagar, ajustar o extender límites de tiempo | Toasts que desaparecen con información única; cualquier cuenta regresiva que avance sola |
| 2.3.3 Animación por interacción | AAA | Poder desactivar movimiento no esencial | Respetar `disableAnimations` (seguimiento de cámara, transiciones) |
| 2.5.1 Gestos de puntero | A | Alternativa de un toque a gestos complejos | Pinch-zoom del mapa: botones +/− o vista de lista |
| 2.5.7 Movimientos de arrastre | AA | Alternativa sin arrastrar | Hojas deslizables (bottom sheets): botón para expandir/cerrar |
| 2.5.8 Tamaño del objetivo | AA | ≥ 24×24 (plataforma: 48 dp Android) | Todos los botones; chips del selector de temas |
| 3.2.x Predecible | A/AA | Sin cambios de contexto inesperados | Avance automático de fase del viaje: anunciarlo, no saltar sin aviso |
| 3.3.1/3.3.3 Identificación y sugerencia de error | A/AA | Errores en texto y con sugerencia | Búsqueda sin resultados, sin GPS, sin red |
| 4.1.2 Nombre, función, valor | A | Todo control expone nombre y estado | Botones de ícono, interruptores de ajustes, idioma |
| 4.1.3 Mensajes de estado | AA | Estado anunciado sin mover el foco | ETA, cambio de fase, "Te quedan 2 paradas", toasts |

Textos y "Understanding" de cada criterio: https://www.w3.org/WAI/WCAG22/Understanding/ (por ejemplo https://www.w3.org/WAI/WCAG22/Understanding/status-messages.html, que define mensaje de estado como cambio de contenido que no es cambio de contexto e incluye progreso de un proceso y estado de espera).

---

## 4. Flutter: prácticas y trampas

### Semantics
- `Semantics(label, value, hint, header/headingLevel, button, liveRegion, sortKey, container, explicitChildNodes, excludeSemantics, onTapHint, onLongPressHint, customSemanticsActions, role)`; `MergeSemantics` para que una tarjeta se lea como una unidad; `ExcludeSemantics` para decoraciones. https://api.flutter.dev/flutter/widgets/Semantics-class.html
- **Encabezados en Android desde Flutter 3.38.0**: [E] el puente de Android pasó a leer `headingLevel` y dejó de respetar `header: true`; TalkBack dejó de anunciar encabezados (iOS no se afectó). Los tests que verifican la flag seguían pasando. La corrección es el PR #179681; mientras tanto, poner `headingLevel` además de `header: true`. https://abra.ai/blog/flutter-3-38-0-how-an-accessibility-upgrade-broke-android-headings
- [I] Tarjeta de opción: `MergeSemantics` + un `label` armado en lenguaje natural ("Recomendado. Línea D11. Caminás 4 minutos. Pasa en 6 minutos. Llegás 14:32.") y el botón "Empezar viaje" como acción separada; el badge visual se excluye para no leerlo dos veces.

### Anuncios: `SemanticsService.announce` está deprecado
- [E] Android 16 depreca `announceForAccessibility` y los eventos `TYPE_ANNOUNCEMENT` porque generan experiencias inconsistentes en TalkBack. Alternativas que propone: título de ventana/panel (`setAccessibilityPaneTitle`) para cambios grandes de UI, **live regions** para cambios críticos ("con moderación, pueden anunciar en cada actualización") y el mecanismo de error para errores. https://developer.android.com/about/versions/16/behavior-changes-all
- [E] En Flutter, `SemanticsService.announce` está deprecado (después de 3.35) en favor de `SemanticsService.sendAnnouncement(View.of(context), mensaje, textDirection)`; la doc aclara que Android deprecó estos eventos porque obligan a TalkBack a vaciar su cola de habla, y recomienda usar `Semantics` para disparar anuncios de forma implícita. Antes de llamar, verificar `MediaQuery.supportsAnnounceOf(context)`. `assertiveness` solo tiene efecto en web. https://api.flutter.dev/flutter/semantics/SemanticsService/announce.html · https://api.flutter.dev/flutter/semantics/SemanticsService/sendAnnouncement.html
- [E] `liveRegion: true` produce un anuncio cortés automático en Android e iOS aunque el widget no tenga foco; puede no decirse si el sistema ya está hablando. SnackBar es el ejemplo típico. https://api.flutter.dev/flutter/semantics/SemanticsProperties/liveRegion.html (mencionado en la doc de `SemanticsConfiguration.liveRegion`: https://api.flutter.dev/flutter/semantics/SemanticsConfiguration/liveRegion.html)
- [I] Regla para BondiUY: la tarjeta de fase activa es una live region cuyo `label` cambia **solo cuando cambia algo que la persona necesita** (cambio de fase, "Llega en 1 min", "Te quedan 2 paradas", "Bajá en la próxima"). No meter el contador de segundos ni la distancia que cambia a cada metro dentro de la live region: redondear y anunciar en umbrales. `sendAnnouncement` solo para lo que no tiene un widget visible.

### Texto y preferencias del sistema
- [E] Android 14 introdujo escalado de fuente no lineal hasta **200 %**; Flutter lo soporta desde 3.16 vía `TextScaler`. `textScaleFactor` está deprecado; usar `MediaQuery.textScalerOf(context)` y `TextScaler.scale`. Probar la UI al 200 %. https://docs.flutter.dev/release/breaking-changes/android-14-nonlinear-text-scaling-migration · https://docs.flutter.dev/release/breaking-changes/deprecate-textscalefactor
- [E] `MediaQueryData` expone `accessibleNavigation` (lector de pantalla activo), `boldText`, `disableAnimations`, `highContrast` (solo se actualiza en iOS 13+ y Android API 34+), `invertColors`, `textScaler`, `supportsAnnounce`. https://api.flutter.dev/flutter/widgets/MediaQueryData-class.html · https://api.flutter.dev/flutter/widgets/MediaQueryData/highContrast.html
- [I] Con `accessibleNavigation` activo: no autoavanzar fases sin anuncio, no ocultar controles por inactividad, mostrar la vista de lista del recorrido en vez del mapa como contenido principal. Con `disableAnimations`: cámara del mapa sin animación, transiciones cortas. El "achicar la cifra para que entre" del trip card (commit `d0a5680`) no debe anular la escala de texto del usuario más allá de lo necesario.

### Tests automáticos (flutter_test)
- [E] `meetsGuideline(androidTapTargetGuideline)` (48×48), `iOSTapTargetGuideline` (44×44), `labeledTapTargetGuideline` (todo lo que tiene tap o long-press tiene etiqueta), `textContrastGuideline`; requieren `tester.ensureSemantics()`. Flutter aclara que no equivalen a cumplir WCAG y recomienda además Accessibility Scanner, el inspector de Xcode y probar con TalkBack/VoiceOver. https://docs.flutter.dev/ui/accessibility/accessibility-testing
- [I] Correr los cuatro en cada pantalla principal, en al menos un tema claro y uno oscuro y con `textScaler` 2.0. `textContrastGuideline` no mide texto pintado en un canvas ni contraste no textual (1.4.11): eso hay que medirlo aparte sobre los tokens de los 14 temas.

### CustomPaint (el mapa)
- [E] `CustomPainter.semanticsBuilder` devuelve una lista de `CustomPainterSemantics` (rect + `SemanticsProperties`) para describir regiones del canvas; si devuelve null, el painter no agrega nodos. Implementar también `shouldRebuildSemantics`. https://api.flutter.dev/flutter/rendering/CustomPainterSemantics-class.html · https://api.flutter.dev/flutter/rendering/CustomPainter/semanticsBuilder.html

### Flutter web (demo)
- [E] La semántica en web viene apagada por rendimiento: el usuario tiene que activar un botón invisible con `aria-label="Enable accessibility"`. Se puede forzar con `SemanticsBinding.instance.ensureSemantics()` cuando `kIsWeb`. Los roles de `SemanticsRole` se traducen a roles ARIA. Desde Flutter 3.50 hay mejoras de foco (se preserva al cambiar de rol, se restaura al cerrar diálogos), Escape cierra tooltips, y el modo página completa permite zoom hasta 500 %. Para depurar: `--dart-define=FLUTTER_WEB_DEBUG_SHOW_SEMANTICS=true`. https://docs.flutter.dev/ui/accessibility/web-accessibility · https://docs.flutter.dev/ui/accessibility/assistive-technologies
- [I] En la demo, llamar `ensureSemantics()` al arrancar (es una demo para mostrar, el costo de rendimiento es aceptable) y revisar el orden de foco con Tab: el marco del teléfono simulado no debe atrapar el foco ni ser leído como contenido.

---

## 5. Cómo presentan el mapa las apps accesibles

- [E] El mapa es contenido no textual (WCAG 1.1.1): necesita una alternativa breve y, para lo complejo, una descripción larga aparte. La recomendación práctica habitual es dar siempre una alternativa sin mapa (lista de lugares, indicaciones o direcciones), porque el lector de pantalla recorre en orden lineal y el mapa distribuye la información en el espacio; para rutas, complementar el color con flechas o puntos numerados. https://boia.org/blog/interactive-maps-and-accessibility-4-tips · https://mgifford.github.io/ACCESSIBILITY.md/examples/MAPS_ACCESSIBILITY_BEST_PRACTICES.html · https://mn.gov/mnit/media/blog/?id=38-752602
- [E] Lo que muestran las apps de referencia a lectores de pantalla son pasos y avisos (Google Maps, Moovit, Transit), no el mapa.
- [I] Para BondiUY: el canvas lleva **una sola** etiqueta-resumen ("Mapa. Tu ubicación, parada Av. Italia y Comercio a 80 metros, ruta del D11 hasta Tres Cruces") y se excluye del recorrido detallado; la fuente de verdad accesible es la **lista de pasos** del viaje (caminar, esperar, viajar con paradas, caminar), navegable y siempre disponible. Opcional: `semanticsBuilder` con nodos para "Tu ubicación", "Parada de subida", "Parada de bajada" y "Destino", en orden con `sortKey`.

---

## 6. Contexto uruguayo

- **Ley 18.651 (2010), protección integral de personas con discapacidad.** [E] Art. 82: son barreras en el transporte las del acceso y uso del transporte público; los vehículos deben permitir el ascenso y descenso de personas con discapacidad y movilidad reducida. Art. 83: transporte colectivo gratuito (condiciones en el Decreto 176/021). **Art. 85: las empresas de transporte colectivo terrestre deben dar publicidad suficiente, legible y entendible, de las frecuencias de las unidades accesibles y un servicio de consulta telefónica**, exhibida en unidades, terminales y paradas principales. Art. 86: las adecuaciones se consideran en la renovación de flota (Decreto 224/016; resolución MTOP de 2020 tras fallo de la Suprema Corte). https://impo.com.uy/bases/leyes/18651-2010 · https://impo.com.uy/bases/leyes/18651-2010/85 · https://impo.com.uy/bases/resoluciones-mtop-originales/SN20200722018-2020
  - [I] El art. 85 obliga a las empresas, no a una app de terceros, pero indica un dato que el usuario tiene derecho a conocer: si el ómnibus que viene es accesible. Si los datos del STM lo traen, mostrarlo en la tarjeta ("Piso bajo").
- **Accesibilidad digital (AGESIC).** [E] Art. 88 de la Ley 19.924 (Presupuesto 2020-2024), reglamentado por el Decreto 406/022: obligatorio para todos los organismos públicos, y puede extenderse a sectores privados; el ámbito incluye explícitamente **aplicaciones móviles**. Los requisitos técnicos se basan en WCAG 2.1 niveles A y AA. BondiUY, como app privada, hoy no está alcanzada [I], pero es la vara local. https://www.impo.com.uy/bases/decretos/406-2022 · https://www.impo.com.uy/bases/leyes/19924-2020/88 · https://www.gub.uy/agencia-gobierno-electronico-sociedad-informacion-conocimiento/accesibilidad-entornos-digitales
- **Flota de Montevideo.** [E] Observatorio de Movilidad, datos al 1 de marzo de 2021: 369 de 1.530 ómnibus con piso bajo (24,1 %) y 426 con plataforma elevadora (CUTCSA 24,3 %, COETC 26,5 %, COMESA 11,7 %, UCOT 29,2 %). Desde 2019 (Res. 4787/19) las unidades nuevas deben ser de piso bajo; un documento municipal proyecta 70 % de piso bajo en 2025 (no verificado como dato real). En octubre de 2025 la flota eléctrica llegaba a 177 unidades de 1.547, todas de piso bajo. https://montevideo.gub.uy/sites/default/files/biblioteca/flotadetransportepublicosegunaccesibilidad_0.pdf · https://www.montevideo.gub.uy/sites/default/files/mesdelosderechosdelaspersonascondiscapacidad.pdf · https://www.elobservador.com.uy/nacional/montevideo-suma-50-nuevos-omnibus-electricos-cutcsa-anuncia-que-proximamente-se-incorporaran-60-unidades-mas-n6021632
  - No se encontró una cifra oficial vigente de 2026 ni información sobre anuncios audiovisuales de parada a bordo en Montevideo. [Hueco de evidencia] [I] Si no hay anuncios a bordo confiables, el aviso de bajar de la app pesa todavía más para personas ciegas.

---

## 7. Checklist priorizada para BondiUY

P0 = bloquea el uso con lector de pantalla o pone en riesgo el viaje. P1 = barrera importante para algún grupo. P2 = mejora.

### Transversal
- **P0** Todo control con tap o long-press tiene etiqueta (pasa `labeledTapTargetGuideline`); botones de ícono con nombre en ES y EN.
- **P0** Contraste 4,5:1 en texto y 3:1 en componentes y ruta del mapa, verificado en los 14 temas (claro y oscuro), con test automatizado sobre los tokens.
- **P0** Escala de texto del sistema hasta 200 % (`TextScaler`) sin texto cortado ni solapado en ninguna pantalla; test de widget con `TextScaler.linear(2.0)`.
- **P0** Objetivos táctiles ≥ 48×48 dp (`androidTapTargetGuideline`).
- **P1** Encabezados de pantalla con `header: true` **y** `headingLevel` (bug de Flutter 3.38 en Android).
- **P1** El color nunca es el único medio (línea, recomendado, estado, tramo a pie vs. en ómnibus).
- **P1** Respetar `disableAnimations` y `boldText`.
- **P2** Orientación horizontal soportada o justificada (1.3.4).

### Home / mapa
- **P0** El canvas tiene una etiqueta-resumen y no se recorre píxel a píxel; el contenido accesible está fuera del mapa.
- **P0** "¿A dónde vas?" es lo primero en el orden de foco y se anuncia como campo de búsqueda.
- **P1** Zoom/pan con alternativa de un toque (botones +/−, "centrar en mí") – 2.5.1 / 2.5.7.
- **P2** `semanticsBuilder` con nodos para ubicación, paradas y destino.

### Búsqueda
- **P0** Resultados anunciados como lista con cantidad ("5 resultados"); sin resultados → mensaje en texto con sugerencia (3.3.1/3.3.3), vía live region, sin mover el foco.
- **P1** Teclado no tapa resultados con fuente al 200 %; tolerancia a errores de tipeo y abreviaturas ("Av", "18 de Julio").

### Tarjetas de opciones
- **P0** Cada tarjeta se lee como una unidad en lenguaje natural (`MergeSemantics`): recomendado, línea, minutos a pie, "pasa en N minutos", hora de llegada; "Empezar viaje" como botón aparte con hint.
- **P0** "Recomendado" dicho en texto, no solo marcado con color o borde.
- **P1** Actualizaciones de "Pasa en N min" en las tarjetas **no** como live region (serían anuncios constantes con varias tarjetas); solo se actualiza el texto.
- **P2** Mostrar "Piso bajo" si el dato existe (Ley 18.651 art. 85).

### Guía de viaje (todas las fases)
- **P0** Cambio de fase anunciado (live region en la tarjeta de fase o `sendAnnouncement` solo si `supportsAnnounce`), sin mover el foco, con el título de la fase como header.
- **P0** Lista de pasos del recorrido disponible en todo momento como alternativa al mapa.
- **P0** Botones manuales ("Ya estoy en la parada", "Ya subí", "Ya me bajé") siempre visibles, grandes, al alcance del pulgar, con confirmación deshacible (no doble toque obligatorio ni long-press).
- **P0** Ninguna fase avanza ni se cierra por tiempo sin aviso; si la app autoavanza por GPS, se anuncia y se puede volver atrás (2.2.1, 3.2).
- **P1** Con lector de pantalla activo (`accessibleNavigation`), los controles no se ocultan por inactividad.

#### Caminar a la parada
- **P0** Distancia y dirección en texto ("80 m, seguí por Av. Italia hacia el este") y nombre/número de la parada.
- **P1** Anunciar en umbrales (100 m, 50 m, "llegaste"), no a cada metro.
- **P2** Descripción de la parada si existe (refugio, mitad de cuadra) – Azenkot 2011, StopInfo 2014.

#### Esperar el ómnibus
- **P0** ETA en texto legible por lector ("D11 pasa en 6 minutos"), redondeada, anunciada solo al cambiar de minuto relevante y al "llega en 1 minuto".
- **P0** Aviso de llegada inminente con vibración distinta, además de visual.
- **P1** Si llegan varias líneas a la vez, decir cuál es la tuya ("Viene el D11; el anterior es el 121, no es el tuyo") [I, a partir de Azenkot 2011].

#### Viajar
- **P0** Paradas restantes en texto, aviso anticipado (1–2 paradas antes) y "Tocá el timbre para bajar" visual + vibración + (si hay lector) anuncio; nunca solo sonido.
- **P0** El aviso de bajar persiste en pantalla hasta que la persona lo confirma o baja; no es un toast que desaparece.
- **P1** El aviso funciona con la pantalla bloqueada (notificación persistente, como Google Maps y Moovit).

#### Caminar al destino
- **P1** Calle donde bajó, dirección y distancia al destino en texto; "llegaste" anunciado.

### Hoja de ajustes
- **P0** Interruptores y selectores exponen nombre y estado (4.1.2); el selector de idioma anuncia el idioma en su propio idioma.
- **P0** El gesto de **long-press para previsualizar** un tema tiene alternativa: toque simple que aplica y se puede deshacer, o acción `onLongPressHint`/`customSemanticsActions` ("Vista previa"). Ninguna función queda solo detrás del long-press (2.5.1 y accesibilidad con TalkBack, donde long-press es doble toque mantenido).
- **P1** Cada tema se nombra en texto ("Oscuro, alto contraste"), no solo por la muestra de color; indicar el seleccionado.
- **P1** La hoja se cierra con botón visible, no solo arrastrando (2.5.7).
- **P2** Un tema de alto contraste que cumpla 7:1, sugerido cuando `highContrast` está activo.

### Avisos / toasts
- **P0** Toasts con información única no desaparecen antes de que se puedan leer, o la info queda también en pantalla (2.2.1); anunciados como mensaje de estado (live region), sin robar el foco (4.1.3).
- **P1** Errores (sin GPS, sin red, sin datos de tiempo real) en texto claro con qué hacer, no solo un ícono.
- **P1** No apilar anuncios: el aviso de bajar tiene prioridad sobre cualquier toast.

### Marco de la demo web
- **P0** Llamar `SemanticsBinding.instance.ensureSemantics()` en web, o la demo es inaccesible hasta que alguien encuentre el botón invisible "Enable accessibility".
- **P1** Orden de foco con Tab que entra en la app y no se queda en el marco del teléfono; foco visible con contraste 3:1.
- **P1** El marco decorativo (bisel, notch, barra de estado falsa) excluido de la semántica.
- **P2** Revisar con `FLUTTER_WEB_DEBUG_SHOW_SEMANTICS=true` y con NVDA / VoiceOver.

---

## Huecos de evidencia
- No se encontró un estudio que evalúe específicamente el aviso de bajada en una app con usuarios ciegos; la necesidad está documentada (Azenkot 2011, Guide Dogs), la solución concreta no.
- Las fuentes sobre Moovit, Transit y Google Maps son de las propias empresas o prensa.
- No hay cifra oficial 2026 de flota de piso bajo en Montevideo ni datos sobre anuncios a bordo.
- WCAG2Mobile sigue en borrador; sus secciones de 1.4.4 y 1.4.10 no están terminadas.
