# Prioridades visuales por vista

Borrador para que Felix lo apruebe antes de tocar la UI (2026-11-30). Responde, para cada
pantalla: quién la mira, qué decide ahí, qué tiene que ver primero, segundo y tercero, y qué
no debe competir por su atención. Las reglas de la sección 2 valen para todas las vistas.

## 1. Quién usa la app y qué le importa

| Persona | Situación | Lo que más pesa al elegir | Lo que no tolera |
|---|---|---|---|
| **Persona mayor** ("la abuela") | Camina despacio, se cansa, no conoce todas las líneas | Caminar poco, no cambiar de ómnibus | Trasbordos, caminatas largas, tener que leer dos veces |
| **Apurada** (trabajo, facultad, un turno médico) | Tiene una hora límite | Llegar antes de una hora | Perder el ómnibus por no salir a tiempo |
| **No conoce la zona** (turista, alguien de otro barrio) | No sabe dónde está la parada ni cómo es el ómnibus | Que sea directo y fácil de seguir | Trasbordos en lugares que no conoce |
| **Con algo a cuestas** (cochecito, bolsas, lluvia, rodilla mala) | Cada cuadra cuesta | Caminar poco | Caminatas largas |

Tres de las cuatro ponen la **caminata** y los **trasbordos** por delante del tiempo. Solo la
persona apurada pone la **hora de llegada** primero. La app hoy recomienda por tiempo.

## 2. Qué cambia de verdad entre las opciones (datos de los 5 viajes grabados)

| Viaje | Llegada (de la primera a la última) | Caminata | Trasbordos |
|---|---|---|---|
| Malvín → Plaza | pocos minutos | 528 – 899 m | todas directas |
| Malvín → Ingeniería | 08:49 – 09:03 (14 min) | **261 m – 1,4 km** | 0 – 1 |
| Colón → Clínicas | 09:13 – 09:28 (15 min) | 183 – 507 m | **0 – 2** |
| Cerro → Tres Cruces | — | **510 m – 2,5 km** | **0 – 3** |
| Pocitos → Ingeniería | — | 352 – 374 m | todas directas |

Tres conclusiones:

1. **El dato que separa las opciones cambia de un viaje a otro.** En Ingeniería y en el Cerro
   lo que más cambia es la caminata (hasta 2 km de diferencia). En Clínicas son los
   trasbordos. En Plaza casi nada cambia. Un diseño que siempre destaca el mismo dato, como la
   hora grande que hice recién, destaca lo que menos ayuda a decidir en la mayoría de los
   viajes.
2. **Lo que es igual en todas las opciones no merece atención.** Si todas son directas,
   "Directo" repetido en cada tarjeta es ruido. Alcanza con decirlo una vez ("Todas
   directas").
3. **La recomendación hoy no sirve para la abuela.** En el Cerro recomienda el 370, que camina
   1,3 km, cuando el 306 + 183 camina 510 m con un trasbordo. Es una decisión de producto, no
   de diseño (ver la sección 6).

Además, la lógica ya calcula en qué gana cada opción ("llega antes", "camina menos", "menos
trasbordos"). Ese dato es justamente el que separa a una opción de las demás, y hoy la tarjeta
casi no lo usa.

## 3. Reglas para todas las vistas

1. **Tres niveles, y uno solo arriba de todo.** Cada vista tiene un solo elemento de nivel 1
   (lo primero que se mira: el más grande y en tinta). De dos a tres elementos de nivel 2
   (17 sp en negrita). Todo lo demás es nivel 3 (14 a 15 sp en gris). Si dos cosas compiten
   por el primer lugar, una baja.
2. **El color es significado, no jerarquía.** Verde: en vivo o lo que ganás. Gris pizarra:
   por horario. Ámbar: cuidado. Rojo: la línea. Azul: vos. El orden lo dan el tamaño, el peso
   y la posición.
3. **Lo que se toca parece tocable, siempre, seleccionado o no.** Tiene que tener contenedor
   (relleno o borde), al menos 48 dp de alto y forma de botón. Nunca texto suelto. La
   selección se marca con relleno de tinta o un borde grueso, además del cambio de peso.
4. **Lo igual se dice una vez; lo distinto, en cada opción.**
5. **Cada número con su unidad y con sentido.** "1,4 km a pie", nunca "1,4" solo. Las
   comparaciones van en palabras ("6 min después"), no hacen falta cuentas.

## 4. Prioridades por vista

### Opciones (la vista donde se decide)

Qué decide la persona: cuál de las opciones tomar, o tomar la recomendada sin pensar.

| Nivel | Qué | Por qué |
|---|---|---|
| **1** | **La razón para elegir esta opción**, en una frase grande: "Caminás 260 m" / "Llegás 08:49" / "Sin trasbordos". Para la recomendada, su mejor dato. | Es lo que separa a esta opción de las demás. |
| 2 | La línea (o las líneas) que tomás, como insignias rojas. | La persona tiene que reconocer el ómnibus en la calle. |
| 2 | Cuándo pasa y si llegás a tomarlo: "El 427 pasa en 2 min" en verde, o en ámbar "no llegás, el siguiente en 14 min". | Una opción que no se puede tomar no es una opción. |
| 2 | El costo, en palabras: lo que la hace peor que la recomendada ("pero llegás 6 min después"). | Toda elección tiene un precio, y tiene que verse. |
| 3 | El resto: duración, hora de llegada si no es la razón, dónde subís. | Datos que se consultan, no que deciden. |

- **Las elecciones rápidas** ("Llegar antes", "Caminar menos", "Directo") son el índice de lo
  que separa a las opciones. Tienen que ser botones de verdad: los tres con contenedor y borde,
  el elegido relleno en tinta. Esto corrige lo que se perdió con el control segmentado.
- **Lo que sale:** la hora grande fija en todas las tarjetas, porque en la mayoría de los
  viajes no es lo que decide. Y "Directo" cuando todas lo son.

### Caminando a la parada

Qué decide la persona: si se apura o no, y hacia dónde ir.

| Nivel | Qué |
|---|---|
| **1** | **¿Llego?** El veredicto de la carrera ("Llegás con 2 min de sobra" en verde / "Apurate: el 405 llega antes" en ámbar), con la pista dibujada. |
| 2 | Cuánto falta hasta la parada (250 m · 3 min). |
| 2 | Hacia dónde: el mapa, con la parada marcada. |
| 3 | El nombre de la parada, el paso 1 de 4, la hora de llegada final. |

Hoy el número grande es la distancia, y el veredicto hay que deducirlo comparando dos
tiempos. Se invierte.

### Esperando el ómnibus

| Nivel | Qué |
|---|---|
| **1** | **Cuánto falta**: "Llega en 2 min". |
| 2 | **Qué ómnibus**, en grande: la insignia de la línea y su destino ("405 → Pocitos"), para reconocerlo cuando aparece en la esquina. |
| 2 | Si el dato es en vivo o por horario. |
| 3 | La distancia del ómnibus, "hacé seña". |

### En el ómnibus

| Nivel | Qué |
|---|---|
| **1** | **Cuándo bajar**: "Faltan 4 paradas" y, al final, "Bajate en la próxima" (la tarjeta cambia de estado: borde rojo, vibración). |
| 2 | El nombre de la próxima parada. |
| 3 | La hora de llegada, la tira de paradas. |

### Caminando al destino · Llegada · Inicio · Búsqueda

- **Caminando al destino:** nivel 1, cuánto falta (distancia y minutos). El mapa dice hacia
  dónde.
- **Llegada:** nivel 1, la confirmación ("Llegaste"). Nada más compite.
- **Inicio:** nivel 1, "¿A dónde vas?". Las paradas del mapa son nivel 3.
- **Búsqueda:** nivel 1, el campo de destino con el teclado abierto. Después, las sugerencias.

## 5. Cómo lo verificamos (antes de dar algo por bueno)

- **Prueba de 5 segundos** con capturas reales: mostrar la pantalla 5 segundos y preguntar
  "¿cuál te hace caminar menos?", "¿llegás a tomar el ómnibus?", "¿en qué parada bajás?". Si
  hace falta leer dos veces, falla. Lo ideal es hacerla con dos o tres personas reales (de las
  personas de la sección 1); mientras tanto, la hago yo con las capturas, con esas preguntas.
- **Revisión mecánica en los tests:** los objetivos táctiles miden al menos 48 dp, el
  contraste mínimo es 4,5:1, un solo elemento de nivel 1 por vista y ningún texto cortado en
  360 px.
- **Los cinco viajes en video** después de cada cambio, mirados con estas preguntas, no solo
  "¿se ve bien?".

## 6. Decisiones tomadas (Felix, 2026-11-30)

1. **Recomendar para la persona mayor, con una preferencia.** Por defecto pesan más la caminata
   y los trasbordos. Un ajuste "Camino poco / Quiero llegar antes" cambia la recomendación.
2. **Cada tarjeta se explica con una frase completa, ya masticada.** Dice en qué gana esa opción
   comparada con otra, y qué cuesta. Nunca un dato suelto ("Caminás 260 m"), siempre contra qué
   ("en lugar de 1,4 km").
3. **Si no llegás a tomar el primer ómnibus, la opción muestra el siguiente** que sí podés tomar,
   con su hora de llegada real.
4. **Las opciones extremas van detrás de "Ver más opciones"**: 3 trasbordos o más, o solo a pie
   por más de 2 km.

## 7. La frase de cada opción

Ocupa dos líneas, y es lo primero que se lee de la tarjeta:

- **Línea 1, nivel 1 (grande, en negrita): en qué gana**, con la comparación adentro.
- **Línea 2, nivel 2: lo que cuesta, empezando por "pero"**, para que el precio no se esconda.

Reglas para armarla:

1. **Se compara con la recomendada.** La recomendada se compara con las demás ("la que menos
   caminás de todas") y también dice su punto débil si lo tiene. Ninguna opción es perfecta, y
   decirlo genera confianza. Si hay un botón "Caminar menos", la recomendada dice el precio de
   esa otra ("pero hay una donde caminás 580 m y llega 5 min más tarde"): el botón avisa que
   existe, la frase dice si vale la pena tocarlo. Sin botón no se nombra.
2. **Una sola ganancia, y como mucho dos costos si entran cortos** (64 caracteres). Para ordenar costos de igual tamaño
   rige la preferencia de la persona: por defecto, primero la caminata, después los trasbordos,
   después el tiempo.
3. **Siempre con los dos números**: "260 m en lugar de 1,4 km", "llegás 6 min más tarde
   (08:55)". La persona no hace cuentas.
4. **Una tarjeta por razón para elegir.** Una opción que no gana en nada contra la recomendada,
   o que gana lo mismo que otra mejor, pasa a "Ver más opciones".
5. **Lo que es igual en todas las opciones no se nombra.** Si todas son directas, ninguna frase
   dice "directo".

Ejemplos con los viajes reales (la recomendada es la de hoy; con la regla nueva, en algunos
viajes cambia):

| Viaje | Opción | Línea 1 (en qué gana) | Línea 2 (lo que cuesta) |
|---|---|---|---|
| Ingeniería | 405, recomendada | Es la que llega primero: 08:49, sin cambiar de ómnibus | pero caminás 1,4 km |
| Ingeniería | 427 + 405 | Caminás 260 m en lugar de 1,4 km | pero cambiás de ómnibus una vez y llegás 6 min más tarde (08:55) |
| Ingeniería | 427 directo, 104 directo | — no gana en nada: van a "Ver más" | |
| Clínicas | 148 + 546, recomendada | Es la que llega primero: 09:13 | pero cambiás de ómnibus una vez, del 148 al 546 |
| Clínicas | 329 | Un solo ómnibus, sin cambiar | pero llegás 7 min más tarde (09:20) |
| Plaza | D1 | Caminás 580 m en lugar de 900 m | pero llegás N min más tarde |

(Los ejemplos del 2 + D8 y similares dependen de si ganan en algo; si no, van a "Ver más".)

Debajo de la frase, nivel 2: las líneas que tomás como insignias, y cuándo pasa el primer
ómnibus que llegás a tomar. Nivel 3: duración, hora de llegada si no está en la frase, y dónde
subís.

## 8. Orden de trabajo propuesto

1. **Lógica, sin tocar la UI:** las opciones que no ganan en nada y las extremas pasan a "Ver
   más"; el siguiente ómnibus que sí llegás a tomar; la recomendación pesada para la persona
   mayor y la preferencia. Con tests.
2. **La frase:** la redacción de las dos líneas como función pura, con tests de cada ejemplo de
   la tabla en español y en inglés, antes de dibujar nada.
3. **La tarjeta de Opciones** con la frase como titular, y las elecciones rápidas otra vez como
   botones de verdad (con contenedor y borde aunque no estén elegidas).
4. **Prueba de 5 segundos** con capturas de los cinco viajes y las preguntas de la sección 5.
5. Después, las demás vistas según la sección 4 (el veredicto de la carrera primero).

### Paso 1 hecho (2026-11-30)

- `rankOptions` (`lib/logic/trip/recommender.dart`): recomienda según `TripPreference`. Por
  defecto, `walkLess`: cada 100 m después de los primeros 300 m pesan como 3 minutos, y un
  trasbordo como 10. Con `arriveSooner` pesan 1 minuto y 5 minutos. Una opción solo tiene
  tarjeta si gana algo contra la recomendada: llega al menos 3 min antes, camina al menos 150 m
  menos, o tiene menos trasbordos. Las demás, y las extremas (3 trasbordos o más, o solo a pie
  más de 2 km), quedan en `OptionsPhase.more`. La recomendada nunca es extrema si hay otra.
- El contrato suma dos acciones: `showMoreOptions()` y `choosePreference()`.
- Mientras mirás las opciones, el ómnibus que mostrás es el primero que llegás a tomar
  (`BusTracker.choose(catchableFrom:)`). Si pasa más tarde de lo planeado, la hora de llegada
  de la opción se corre en la misma cantidad; nunca antes.
- Medido sobre los 150 planes reales de `test/fixtures/otp_plans_random.json`:
  - las tarjetas por viaje bajan de 5,1 a 2,5 (con 3,3 detrás de "Ver más"), y 51 viajes
    quedan con una sola tarjeta;
  - la recomendada cambia en 23 viajes; en esos se camina 398 m menos en promedio, a cambio de
    llegar 7,7 min más tarde.
- Falta en la UI (pasos 2 y 3): el botón "Ver más opciones" y la preferencia (dónde se elige y
  cómo se guarda). Mientras tanto, las opciones de `more` no se ven.

### Paso 2 hecho (2026-11-30): la frase

- `storyOf` (`lib/ui/options/option_story.dart`) es una función pura con textos en español e
  inglés. Tiene tests con los ejemplos de la tabla de la sección 7
  (`test/ui/option_story_test.dart`).
- Pasarla por los 150 planes reales mostró tres problemas que los ejemplos armados a mano no
  tenían. Los tres quedaron corregidos, cada uno con su test:
  1. **La recomendada se contradecía**: "Es la que menos caminás: 1,3 km, pero caminás 1,3 km".
     Si la primera línea ya dice cuánto caminás, la segunda no lo repite.
  2. **Había tarjetas que competían por la misma razón**: cuatro directas seguidas, todas con
     "Un solo ómnibus, sin cambiar", 41 titulares repetidos en total. La regla pasó a ser **una
     tarjeta por razón para elegir**: la recomendada, más la mejor opción de cada criterio en el
     que la recomendada no es la mejor (llega antes, cambia menos de ómnibus, camina menos).
     Las tarjetas coinciden con los botones de elección rápida. Quedan 2 titulares repetidos (un
     empate en la llegada).
  3. **Una segunda línea de 86 caracteres** ocupaba tres renglones. Ahora van dos costos solo si
     juntos no pasan de 64 caracteres; si pasan, va el primero (el resumen de la tarjeta igual
     muestra los valores).
- Resultado sobre los 150 planes: 1,8 tarjetas por viaje (antes 5,1), 58 viajes con una sola.

### Paso 3 hecho (2026-12-01): la tarjeta de Opciones

- **De arriba hacia abajo:** "✦ Recomendado"; el titular (la frase, 19,5 sp en negrita); el
  costo (15 sp en gris); las líneas como insignias y cuándo pasa el primer ómnibus que llegás
  a tomar; y en chico la hora de llegada, la duración, la caminata y dónde subís. Cada bloque
  ocupa el mismo alto en todas las tarjetas, y el titular y el costo miden lo que necesita la
  tarjeta más larga de ese viaje: no se guarda un renglón que ninguna usa, y con una sola
  opción el panel queda más bajo y se ve más mapa.
- **Las elecciones rápidas vuelven a ser botones**: tienen relleno, borde visible y 46 dp de
  alto aunque no estén elegidas. La elegida va rellena en tinta. Un test lo verifica.
- **"Ver N más"** es un botón con borde, al lado de los puntos. Al tocarlo, el carrusel se
  arma de nuevo con la lista larga y arranca en la primera opción nueva.
- **La preferencia** se elige con el botón ⚙ del encabezado: "¿Qué preferís? Caminar poco /
  Llegar antes", dos opciones grandes. Queda guardada en el teléfono y se aplica al abrir la
  app. Al cambiarla, el carrusel vuelve a la nueva recomendada.

### Paso 5 hecho (2026-12-01): el veredicto de la carrera

- Caminando a la parada con un ómnibus en camino, lo primero que se lee es el veredicto, en
  grande:
  - "Llegás con 2 min de sobra" (en verde si el dato es en vivo);
  - "Llegás justo: apurá el paso" (en ámbar);
  - "Apurate: el D1 llega antes" (en ámbar).

  Debajo va la pista dibujada, con tu distancia y tu tiempo ("250 m · 3 min") y cuándo pasa el
  ómnibus.
- El veredicto calcula con los mismos minutos redondeados que muestra la tarjeta. "3 min"
  contra "Pasa en 5 min" da 2 de sobra, no 1. La primera versión decía 1, y en la captura no
  cerraba la cuenta.
- Esperando, en el ómnibus y al bajar ya respetaban las prioridades de la sección 4 (lo
  primero es "Llega en 3 min", "Faltan 12 paradas", "¡Bajate en la próxima!"), así que no
  cambiaron.

### Paso 4 hecho (2026-12-01): la prueba de 5 segundos

La hice yo, con capturas de los cinco viajes grabados en web y las preguntas de la sección 5.
Todavía falta hacerla con personas reales.

| Pregunta | Resultado |
|---|---|
| ¿Cuál es la recomendada y por qué? | Pasa en los cinco: el titular lo dice en palabras ("Es la que menos caminás: 260 m"). |
| ¿Cuál te hace caminar menos? | Pasa: lo dice el botón "Caminar menos", o el titular si la recomendada es esa. |
| ¿Llegás a tomar el ómnibus? (caminando) | **Fallaba.** En dos viajes decía "Apurate: el D1 llega antes" para un ómnibus que pasaba en 1 min cuando faltaban 3 de caminata, o sea uno que ya no se alcanza. Mientras caminás, ahora vale la misma regla que al elegir: se muestra el primer ómnibus que sí podés tomar (`_pollTrip` con `catchableFrom`), con su test. |
| ¿En qué parada bajás? | Pasa: "Bajate en Ciudadela y Rincón" debajo de "Viajá en el D1", y al final "¡Bajate en la próxima!". |

Además, la prueba encontró dos fallas de legibilidad, ya corregidas con test:

- Con tres botones de elección en un teléfono de 360 px, "Caminás menos" se achicaba hasta
  leerse mal. Ahora, si no entra a tamaño completo, va en dos líneas sin el ícono.
- Con dos ómnibus en el recorrido, "Pasa en 3 min" se cortaba. Ahora el horario ocupa siempre
  su ancho y las insignias se ajustan al espacio que queda.

## 9. Decisiones que quedaban abiertas (ya respondidas en la sección 6)

1. **¿Para quién se recomienda por defecto?** Hoy la app optimiza el tiempo. Propuesta:
   optimizar para la persona mayor (pesan más la caminata y los trasbordos), y ofrecer una
   preferencia "Camino poco / Quiero llegar antes" que reordene la recomendación.
2. **Frase de razón como titular de cada opción** (sección 4, Opciones). Es el cambio más
   grande. Reemplaza la hora grande.
3. **"No llegás a tomarlo"**: cuando el primer ómnibus pasa antes de que puedas llegar a la
   parada, ¿la opción muestra el siguiente ómnibus y su llegada real, o se marca como "no
   llegás"? Hoy solo dice "quizás no llegues".
4. **Opciones extremas**: ¿mostrar viajes con 3 trasbordos (4 ómnibus) o una caminata de 4 km
   sin ómnibus? Para la abuela son ruido. Propuesta: esconderlas detrás de "Ver más opciones".
