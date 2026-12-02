# Accesibilidad: qué hace la app y qué falta

La investigación con fuentes (necesidades de personas ciegas y con baja visión en cada fase del viaje, WCAG 2.2 llevada a una app nativa, trampas de Flutter y contexto uruguayo) está en [a11y-investigacion.md](a11y-investigacion.md). Este documento dice qué quedó implementado, cómo se verifica y qué queda pendiente.

## Cómo se verifica

- `test/ui/a11y_test.dart` recorre el viaje entero, desde el inicio, pasando por ajustes, búsqueda, opciones, caminar, esperar, viajar y caminar al final, hasta la llegada. Lo hace en cuatro combinaciones: Rambla claro al 100 % y al 200 %, Pocitos oscuro al 100 % y Boleto oscuro al 200 %. En cada pantalla exige tres cosas:
  - que pasen las guías de Flutter: objetivos de 48 dp, objetivos con nombre y contraste de texto;
  - que nada desborde;
  - que el lector de pantalla reciba lo que tiene que recibir.

  Escribe además el árbol de semántica en orden de lectura en `build/a11y/<variante>/<pantalla>.txt`. Es lo que "oye" TalkBack, y conviene leerlo cuando cambia una pantalla.
- `test/ui/contrast_test.dart` mide el contraste de cada tinta sobre cada fondo, en los 7 estilos, claro y oscuro: 4,5:1 como mínimo. También mide el texto sobre los rellenos del color de línea.
- `test/ui/a11y_settings_test.dart` comprueba que cada ajuste cambia la app en el momento y lo que oye un lector. También comprueba que el aviso anticipado sale con 3 paradas y no sale con 1.
- `a11y_test.dart` tiene una quinta variante, con todos los ajustes de la app activados sobre un teléfono al 150 %.
- `test/ui/spoken_test.dart` cubre lo que se dice en lugar de lo que se muestra: abreviaturas y minutos.

`textContrastGuideline` no mide lo que se pinta en el canvas del mapa ni el contraste de elementos que no son texto. Eso queda cubierto por `contrast_test` sobre los tokens. Nada de esto reemplaza probar con TalkBack en un teléfono.

## Ajustes de accesibilidad

En Ajustes, la sección **Accesibilidad** está antes de los estilos, para que nadie tenga que pasar catorce tarjetas para llegar a ella. Lo que se elige ahí **se suma** a los ajustes del teléfono y nunca los apaga: si el teléfono pide negrita, hay negrita aunque el ajuste de la app esté apagado. Todo se guarda en el teléfono (claves `a11y-*`) y cambia la app en el momento, sin cerrar la hoja (`lib/ui/accessibility.dart`, `_A11y` en `lib/ui/settings.dart`).

| Ajuste | Qué hace | Por qué la app lo tiene si el teléfono ya lo tiene |
|---|---|---|
| Tamaño del texto: como el teléfono / grande (×1,15) / más grande (×1,3) | Multiplica el tamaño del teléfono, con un tope de 200 % de cada tamaño (`BoostedTextScaler`). En la demo de escritorio arranca en "Grande": el teléfono se dibuja achicado para entrar en la ventana y la letra quedaba chica (`DesktopFrame`) | Mucha gente no sabe dónde está el ajuste del teléfono, o no lo quiere grande en todas las apps |
| Texto en negrita | `boldText` en toda la app | Al sol, con el teléfono en la mano |
| Contraste alto | Cada tinta a 7:1 (WCAG AAA) en lugar de 4,5:1, y sobre los rellenos de color, la tinta que más contrasta (`highContrastInk` en `app_theme.dart`) | El ajuste del teléfono solo llega a Flutter en iOS 13+ y Android 14+; también se respeta cuando llega |
| Reducir movimiento | El mapa salta en vez de deslizarse; no laten los marcadores ni el paso activo | Igual que "quitar animaciones" del teléfono, pero solo en esta app |
| Vibrar con los avisos | Encendido por defecto. Apagado, los avisos siguen en pantalla y en el lector, sin vibrar | En una reunión o con el teléfono en la mesa |
| Avisarme para bajar: 1, 2 o 3 paradas antes | Con 2 o 3, un aviso más ("Te bajás en 3 paradas", 1 pulso) antes del de siempre ("Bajate en la próxima", 3 pulsos). Si un reporte salta varias paradas, avisa igual con la cuenta real | Una persona ciega, mayor o con un cochecito necesita más tiempo para levantarse y llegar a la puerta. El teléfono no tiene un ajuste así |

Cada interruptor se lee con su nombre, lo que hace y si está activado. Cada opción de un grupo dice si es la elegida.

## Qué quedó hecho

**Lector de pantalla**
- **El mapa** es un solo nodo de imagen con un nombre: "Mapa con tu ubicación y las paradas cercanas" o "Mapa del recorrido. Los pasos están en la tarjeta". No se recorre pedazo por pedazo. Lo accesible del viaje está en la tarjeta de pasos.
- **Cada paso del viaje** se lee de una vez. Es un encabezado y una región viva, así que se anuncia solo cuando cambia, sin mover el foco. Por ejemplo: "Llegaste a la parada. Paso 2 de 4. Esperá el D1…".
- **Los minutos del bus** forman una región viva. Hasta 10 minutos se dicen exactos; más lejos se redondean a múltiplos de 5, para que la cuenta atrás no hable a cada minuto (`spokenEta`).
- **En el bus**, "Faltan N paradas para bajarte. Próxima parada: X" es una región viva.
- **La llegada** se anuncia.
- **Las abreviaturas de calles** se dicen enteras (Rbla → Rambla, Av → Avenida, Gral → General…). "~" se lee "unos" y "·" se lee como una pausa (`lib/ui/spoken.dart`).
- **Los textos en mayúsculas** del estilo Boleto se leen en minúsculas (`semanticsLabel`), porque hay lectores que deletrean palabras cortas en mayúsculas.
- **Las tarjetas de opción** dicen si el horario es en vivo o del horario programado. En pantalla eso lo marca un punto, y el color no puede ser el único medio. El paginador dice "Opción n de m".
- **En la búsqueda** se anuncia cuántos lugares aparecieron, y cada resultado es un botón. "No encontramos ese lugar" y los errores se anuncian sin sacar el foco del campo.
- **Los ajustes**:
  - tienen un título y secciones como encabezados (con `headingLevel`, que TalkBack necesita en Flutter 3.38);
  - tienen un botón de cerrar;
  - cada estilo se lee como "Nombre, claro/oscuro. Descripción", es un botón y se elige con un toque;
  - la vista previa con pulsación larga es un extra, no el único camino.
- **Los botones ocultos** (recentrar, cámara) desaparecen también para el lector.
- **El idioma de Flutter**: con `flutter_localizations`, las palabras propias de Flutter ("botón", "seleccionado") salen en español.
- **En la web**, la semántica se enciende al arrancar (`ensureSemantics`). En la web de Flutter viene apagada por defecto.

**Contraste**
- Cada tinta (texto, texto suave, tenue, colores de caminar/bus/en vivo/horario/alerta/peligro) se ajusta sola hasta llegar a 4,5:1 sobre todos los fondos de su estilo (`legibleOn`). Antes, el blanco sobre coral daba 2,3–2,9 en los temas oscuros, y el tenue de Cielo, alrededor de 2,6.
- El texto sobre un relleno de color de línea elige blanco o casi negro según el contraste (`onFill`).

**Texto grande (hasta 200 %, el máximo de Android 14)**
- Ninguna pantalla desborda al 200 %.
- Los textos que se cortaban en una línea pasan a varias (`linesFor`). La tarjeta de opciones crece y las cifras grandes se apilan.
- Los botones de confirmar crecen con el texto (mínimo 52 dp).
- La muestra de cada estilo en ajustes no escala: es un dibujo, no texto para leer.

**Avisos importantes**
- "Tu bus está llegando" y "Bajate en la próxima" quedan en pantalla hasta que la persona toca "Entendido": duran 30 minutos y no 8 segundos. Además vibran con patrones distintos: 2 pulsos para el bus y 3 para bajarse.

**Movimiento**
- Con "quitar animaciones" del sistema, las transiciones del panel, el latido del paso activo y los badges no se animan.

## Qué falta, por prioridad

P0: pone en riesgo el viaje o bloquea el uso con lector. P1: barrera importante para algún grupo. P2: mejora.

- **P0 · Aviso de bajada con la pantalla bloqueada.** Hoy el aviso vive dentro de la app. Hace falta una notificación persistente con alta prioridad, como hacen Google Maps y Moovit, y eso requiere un plugin (`flutter_local_notifications`) y un servicio en primer plano para el GPS.
- **P0 · Probarlo con TalkBack y VoiceOver de verdad,** con alguien que los use todos los días. Los tests verifican la estructura, no si la experiencia se entiende.
- **P1 · Vibración con patrones reales.** `HapticFeedback` no deja elegir duraciones. Los pulsos distintos se arman encadenando llamadas, y en algunos teléfonos se sienten parecidos. Con un plugin de vibración (`vibration`) se puede dar un patrón propio a cada aviso.
- **P1 · Distancias por umbrales al caminar.** Hoy el paso de caminar se anuncia al empezar y al llegar. Falta decir "faltan 100 metros", "faltan 50" sin hablar a cada metro.
- **P1 · Cuando llegan varias líneas juntas,** decir cuál es la tuya ("Viene el D1; el anterior es el 121, no es el tuyo").
- **P1 · Modo lector (`accessibleNavigation`):** no avanzar de paso sin anunciarlo (ya se anuncia) y considerar mostrar la lista de pasos como contenido principal en lugar del mapa.
- **P2 · Nodos de semántica dentro del mapa** (`semanticsBuilder`): tu ubicación, la parada de subida, la de bajada y el destino.
- **P2 · "Piso bajo"** en las opciones, si el dato existe (Ley 18.651, art. 85).
- **P2 · Descripción de la parada** (refugio, mitad de cuadra), si hay datos.
- **P2 · Orientación horizontal**, o la razón por la que no se soporta (WCAG 1.3.4).
