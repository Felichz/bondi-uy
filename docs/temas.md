# Estilos de la app

La app tiene siete familias de estilo, cada una en versión clara y oscura:

| Claro | Oscuro | En el código |
|---|---|---|
| Esencial | Esencial de noche | `rambla` |
| Boleto (EN: Ticket) | Boleto de noche | `boleto` |
| Atardecer | Crepúsculo | `atardecer` |
| Bruma | Madrugada | `bruma` |
| Verano | Noche | `pocitos` |
| Jacarandá | Jacarandá de noche | `jacaranda` |
| Lluvia | Tormenta | `lluvia` |

Los nombres que se ven no son de Montevideo (2026-12-02), por si la app llega a otras ciudades:
"Rambla" pasó a "Esencial" y "Pocitos" a "Verano", y las descripciones ya no nombran la Rambla, la
bahía ni Montevideo. Los ids del código y de la preferencia guardada (`estilo`) siguen siendo los
de antes, para no perder lo que cada persona eligió; por eso este documento y DESIGN.md hablan de
"Rambla" cuando se refieren al código.

Además está "Cielo", que no es un estilo propio sino una elección: dibuja el cielo (y la luz) que
corresponde a la hora. Se eligen en el ⚙ (Ajustes), desde la pantalla inicial o desde las opciones.
Un estilo cambia los colores y también las letras, el mapa y, según el caso, las esquinas, los
íconos y cómo responde un botón al tocarlo.

En Ajustes, "Cielo" va arriba a todo el ancho y debajo una grilla: las versiones claras a la
izquierda y las oscuras a la derecha, una familia por fila. Tocar una tarjeta elige la familia
(clave `estilo`) y la luz (clave del modo: claro u oscuro). La sección "Claro u oscuro" sigue
disponible (incluye "como el teléfono") y solo se esconde con "Cielo", que trae su propia luz.

En la demo web de escritorio, con "Cielo" elegido, junto al idioma aparece la hora del cielo con un
botón que pasa el día rápido (el día entero en unos 45 s): la app
y la página van del día a la noche. Otro botón vuelve a la hora real (`skyOffsetProvider`,
`_DayButton` en `lib/ui/web/web_frame.dart`). Con otro estilo no aparece.

Cada cielo de Cielo es un estilo entero (letra, dibujo, esquinas). Lo que se mueve de a poco es la
luz: media hora antes y media hora después de cada cambio, la franja del cielo deja ver la del
siguiente, el mapa toma un tinte de su luz (como mucho un octavo: con más, el mapa perdía
contraste y quedaba gris) y la página de alrededor también (`skyDriftAt` en
`lib/ui/theme/sky.dart`). En el momento del cambio la mezcla es mitad y mitad de los dos lados, así
que la luz no salta. Las letras, las hojas y las tintas cambian de una vez: una tinta a mitad de
camino sobre una hoja a mitad de camino quedaba gris sobre gris. Por lo mismo, cuando pasa de clara a
oscura la página toma solo un toque (como mucho un 15 %) de la otra luz. Ese cambio, y cualquier cambio de estilo, luz o
contraste, se desvanece en algo más de un segundo (`LookFade` en `lib/ui/look_fade.dart`). Con
"reducir movimiento" es directo.

En la demo, el botón del día va rápido lejos de los cambios (diez minutos por décima de segundo) y
lento cerca (uno), así que cada cambio dura unos seis segundos y el día entero unos 45.

Ninguna elección cierra la hoja: la app se rearma detrás y se ve el cambio. **Mantener apretado** un
estilo (dedo o clic) desvanece la hoja y el oscurecido de atrás y muestra la app en ese estilo hasta
soltar; no elige nada (`skinPreviewProvider`). La hoja lo avisa con un texto debajo de "Estilo".

## Esencial (`rambla`, el original)

Es el que describe [DESIGN.md](../DESIGN.md): hojas blancas (grafito de noche) con un degradé
apenas visible, sombras largas, letra del sistema, íconos redondeados y esquinas amplias.

## Boleto

Está tomado del boleto de papel del ómnibus: papel crema, tinta azul marino para el texto y rojo
para la línea.

- **Papel.** Las hojas llevan grano, un filete impreso a 5 px del borde y la sombra corta de un
  papel apoyado sobre el mapa. Las esquinas son de papel cortado (radio de 5 como máximo, también
  en los botones redondos).
- **Troquel.** Las hojas de opciones y de viaje tienen una línea de puntos con dos muescas
  laterales (`Perforation`), como la parte que se corta del boleto. Separa lo que se decide
  (las elecciones, los pasos) de lo demás.
- **Letras.** Barlow para el texto corrido, Barlow Condensed para títulos y rótulos (los rótulos
  y los botones de acción van en mayúsculas espaciadas) e IBM Plex Mono para los números de línea,
  como la numeración impresa del boleto. Las tres tienen licencia OFL (`assets/fonts/`).
- **Sellos.** Las elecciones rápidas ("Caminar menos", "Llegar antes") son sellos de goma: borde
  de tinta y, al elegir una, un golpe corto que la deja apenas torcida. "Recomendado" es un sello
  rojo de doble borde. Al llegar, el boleto queda picado: un sello redondo verde con el tilde.
- **Íconos.** Pictogramas propios (`lib/ui/theme/glyphs.dart`): el ómnibus de perfil, el
  caminante, el corredor, la parada (un cartel con el ómnibus) y la bandera de destino. El resto
  usa la variante de esquinas rectas de Material.
- **Mapa.** Paleta de plano impreso (tierra crema `#F1E9D6`, agua `#BFD5D0`; de noche, azul marino
  `#171C29`). Nombres en letra condensada; los globos llevan borde de tinta.
- **Toque.** El papel no se encoge: el botón baja un poco, como apretado contra la mesa, y la
  onda es la simple (`InkRipple`), sin el brillo de Rambla.

| Rol | Claro | Oscuro |
|---|---|---|
| Papel (arriba → abajo) | `#FBF6EA` → `#F5EDDB` | `#242B3D` → `#1D2333` |
| Texto | `#1F2533` | `#EDE4CF` |
| Acción principal | azul marino `#22305A` | crema `#EDE4CF` |
| Caminar / tu ubicación | `#24489A` | `#93AAE6` |
| Ómnibus / línea | `#C8372D` | `#F07459` |
| En vivo | `#2D7A4B` | `#63C48D` |

Cada color significa lo mismo que en Rambla: cambian los tonos, no los roles.

## Los cielos

Salieron de una regla, que vale para cualquier estilo nuevo: **un ambiente, una letra con carácter
para los títulos, dos colores que importan (la tinta y la línea), y nada más**. En el primer intento
(Riso, Palacio art déco, Jardín) cada estilo juntaba varios recursos a la vez (trama, chaflanes,
filetes, sombras desplazadas, dos o tres letras) y ninguno quedó limpio; el único que funcionó,
Atardecer, tenía un solo gesto propio y el resto callado.

Todos los cielos usan las formas, los íconos y la letra de texto de Rambla. Lo que cambia:

- **La banda.** Arriba de la pantalla, sobre el mapa, una franja con el degradé del cielo que se
  funde en el mapa (`SkyBand`), y en ella el gesto de cada uno.
- **Las hojas.** De día, casi blancas, con un toque del cielo (más claras arriba, como la banda).
  De noche, del color del cielo oscuro.
- **El mapa.** La tierra, las manzanas y el agua toman la luz del cielo (`MapStyle.under`); las
  calles y los nombres quedan como en Rambla para que el mapa se siga leyendo.
- **Los títulos.** Cada familia tiene su letra, la misma de día y de noche (todas OFL, en
  `assets/fonts/`).
- **El botón principal.** Una píldora.

| Cielo | Cuándo | Gesto | Letra de títulos | Tinta / línea |
|---|---|---|---|---|
| Atardecer | la Rambla a las 19:40 | el sol bajo, durazno a lila | Fraunces | `#3A2B4F` / `#D23C5C` |
| Bruma | niebla de mañana sobre la bahía | franjas de niebla desenfocadas | Newsreader | `#26364A` / `#C24A3E` |
| Pocitos | mediodía de verano | horizonte con una ola, mar turquesa | Bricolage Grotesque | `#0E3B5C` / `#E2483A` |
| Jacarandá | noviembre en Montevideo | pétalos lila sueltos | DM Serif Display | `#3B2E5A` / `#C93C5B` |
| Lluvia | una tarde gris de invierno | gotas finas en diagonal | Young Serif | `#2B3440` / `#D2513C` |

Las versiones oscuras (Crepúsculo, Madrugada, Noche, Jacarandá de noche, Tormenta) son otro `Sky`
con el mismo gesto en la banda, a media luz: el sol de Crepúsculo es un resplandor bajo y ancho que
se apaga en campana (con una rampa lineal se veía el borde de un disco), la
niebla y la lluvia se ven más tenues, Noche lleva luna y estrellas. Sus líneas son corales cerca
del ámbar; por eso de noche "cuidado" pasa a amarillo (`#F5CF5A`). Cada color sigue significando lo
mismo que en Rambla.

### Cielo: el cielo de la hora

Calcula la salida y la puesta del sol en Montevideo (aproximación de la NOAA, con UTC−3 todo el
año) y elige:

- hasta hora y media antes de que salga el sol: **Noche**;
- hasta 20 minutos antes: **Madrugada**;
- las dos primeras horas del día: **Bruma**;
- hasta una hora y media antes de la puesta: **Pocitos** (en noviembre, **Jacarandá**);
- hasta media hora después de la puesta: **Atardecer**;
- hasta hora y media después: **Crepúsculo**;
- después: **Noche**.

Lluvia solo se elige a mano (elegirla sola pediría un servicio del clima). Se revisa una vez por
minuto; cuando cambia el cielo, la app se rearma (pasa pocas veces al día).

### Titulares que no entran

Las serif son más anchas que la letra del sistema. Si con la letra de un cielo algún titular de las
opciones no entra en dos renglones, todos los titulares de ese viaje achican su letra un poco, en
pasos de 4 %, hasta un 80 %. El alto de la tarjeta sale de la letra real, no de un renglón fijo.

## Cómo está armado

- `lib/ui/theme/look.dart`: `Skin`, `BondiLook` (letras, esquinas, mayúsculas, números) y
  `skinProvider`. El estilo en uso también queda en la global `look`, para los painters del mapa y
  para `rr()` (radio de esquina), igual que el idioma de los textos.
- `lib/ui/theme/app_theme.dart`: `BondiColors.forSkin` y `themeBondi(brillo, estilo)`.
- `lib/ui/theme/sheet.dart`: el boleto (`_Ticket`), el papel, el filete y `Perforation`.
- `lib/ui/theme/sky.dart`: los cielos (`Sky`), la hora del sol (`sunMinutes`, `skyAt`),
  `resolvedSkinProvider` (el estilo que se dibuja, con "Cielo" ya resuelto) y la banda (`SkyBand`).
  Los colores de la app y del mapa de cada cielo se derivan de su `Sky`; no son paletas escritas a
  mano.
- `lib/ui/theme/glyphs.dart`: `BIcon` reemplaza a `Icon` en la UI; dibuja el pictograma del estilo
  o el ícono que corresponde. El mapa usa `paintGlyphFor`.
- `lib/ui/settings.dart`: la hoja de Ajustes. Cada estilo se muestra con una tarjeta de muestra
  dibujada en su propio estilo y su luz, aunque la app esté en otro. La hoja dibuja su propio fondo
  y el oscurecido lo pone la pantalla (`SettingsScrim`), para que los dos se desvanezcan en la
  vista previa.

### La página de la demo web

La página alrededor del teléfono (la presentación y "por dentro") sigue al estilo, pero apenas: es
gris neutro a propósito, para que lo que se vea sea el teléfono. Del estilo toma la luz (clara u
oscura), un tinte muy leve de su cielo (o del papel de Boleto; Rambla queda en gris puro) y el
color de su línea como único acento, en el logo y en el idioma elegido. Las letras y el texto son
siempre los de Rambla. Sigue a lo elegido (`chosenLookProvider`), no a la vista previa: mientras se
mantiene apretado un estilo, solo cambia el teléfono. Con "Cielo" no hay botón de claro u oscuro,
porque la luz la pone la hora.

## Tests

- `test/ui/settings_test.dart`: elegir Boleto cambia letras, esquinas y modo, y se mantiene al
  planear un viaje; "Cielo" dibuja el cielo de la hora (con el reloj simulado); cada oscura está a
  la derecha de su clara y tocarla elige familia y luz; elegir la preferencia no cierra la hoja;
  mantener apretado muestra el estilo y al soltar vuelve; el idioma se cambia desde la hoja.
- `test/ui/sky_test.dart`: la hora del sol en Montevideo, qué cielo y qué luz tocan a cada hora,
  y que cada familia tiene su cielo claro y su oscuro con la misma letra.
- `test/ui/main_flow_test.dart`: el viaje completo corre en Boleto y en cada cielo, de día y de
  noche (capturas `build/capturas/<estilo>[_dark]_*`).
- `test/ui/option_choices_test.dart`: en cada estilo, los titulares de las opciones entran enteros y
  la tarjeta tiene el alto justo.
- El harness carga todas las letras: sin ellas Flutter usa su letra de prueba (cada carácter es un
  cuadrado) y los textos miden otra cosa.
- Para grabar un video web en un estilo: `lib/main_video.dart` lee `?estilo=<id>` (por ejemplo
  `?estilo=atardecer`).

## Para agregar otro estilo

Si es un cielo: dos `Sky` nuevos en `sky.dart` (claro y oscuro, y su caso en `Sky.of`), un valor
en `Skin`, su fila en `_families` de Ajustes, sus textos (`<id>` y `<id>-dark`) y una variante en
los tests. Si no:

1. Un valor nuevo en `Skin` y su `BondiLook` (familias de letra, y qué cambia en `radius`, `title`,
   `label`, `caps` y `numbers`).
2. Sus colores en `BondiColors.forSkin` y su `MapStyle`.
3. Si tiene material propio (como el papel de Boleto), una rama en `Sheet`.
4. Sus íconos en `glyphs.dart` (o los de Material).
5. Su muestra y textos en Ajustes (`_SkinChoice`, `_Sample`).
6. Una variante en `main_flow_test.dart`.

## Idioma

Se cambia en Ajustes, sección "Idioma" (Español / English), y se guarda (clave `idioma`). En la
demo web también está el selector "ES | EN" arriba a la derecha del marco, al lado del botón de
claro u oscuro. La dirección `?lang=es` o `?lang=en` tiene prioridad sobre lo guardado.
