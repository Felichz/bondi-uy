# Planificador en el teléfono

Un planificador de viajes que corre en la app, sin OTP ni servidor, y que da los mismos resultados que OTP 2.7 (el que usaba la app antes; se borró el 6/12/2026). Usa dos archivos que se generan desde los datos abiertos:

| Archivo | Qué tiene | Tamaño (gzip) |
|---|---|---|
| Horarios de un tipo de día (`weekday.bin.gz`, `saturday.bin.gz`, `sunday.bin.gz`) | paradas, líneas y todos los viajes de ese día, del GTFS de la Intendencia; cada patrón guarda su forma (`shape_id`) y su cartel (`trip_headsign`) | 184 / 152 / 135 KB |
| Calles (`streets.bin.gz`) | las calles por las que se puede caminar, de un recorte de OSM del área metropolitana | 348 KB |

Los archivos que usa la app están en `assets/planner/` (los horarios de `build/timetable/*.bin.gz` y las calles de `build/streets.bin.gz`, copiados).

El código está en `lib/logic/transit/`:

- `timetable.dart`: el formato de los horarios. Los viajes de una línea que paran en las mismas paradas forman un *patrón*; la mayoría de los viajes de un patrón tarda lo mismo entre paradas, así que esos tiempos se guardan una vez y cada viaje es solo "plantilla + hora de salida".
- `streets.dart`: el grafo de calles y las caminatas, calculadas como las calcula OTP (ver abajo).
- `raptor.dart`: la búsqueda (RAPTOR). En la vuelta *k* encuentra a dónde se llega con *k* buses, recorriendo cada patrón una vez. `route()` devuelve el viaje que llega más temprano; `routeOptions()` devuelve varias opciones (ver "Alternativas").
- `lib/logic/services/local_planner.dart`: `PlannerLocal`, el `TripPlanner` de la app. Arma los viajes con la misma forma que `interpretPlanOtp` (ver "En la app").

## Armar los archivos

```
dart run tool/build_timetable.dart --gtfs <GTFS descomprimido> --out build/timetable
osmium extract -b -56.46,-34.98,-55.93,-34.66 -s smart -o montevideo.osm.pbf uruguay-latest.osm.pbf
dart run tool/build_streets.dart --osm montevideo.osm.pbf --out build/streets.bin
```

El GTFS sale de la API de la Intendencia (`/api/transportepublico/buses/gtfs/static/latest/google_transit.zip`) y el OSM de Uruguay de Geofabrik (`south-america/uruguay-latest.osm.pbf`). El recorte deja las paradas de la STM con ~5 km de margen, para que las caminatas de los bordes tengan calles. Los dos tardan segundos; `build_streets.dart` lee el `.osm.pbf` con un lector propio (osmium solo hace falta para el recorte).

## Qué tan parecido es a OTP

`tool/compare_otp.dart` hacía las mismas consultas a los dos y comparaba la hora de llegada más temprana (se borró con OTP el 6/12/2026; está en la historia de git). Medido el 4/12/2026 contra OTP 2.7.0 con el grafo del área metropolitana, con 2000 consultas al azar: origen y destino a menos de 300 m de una parada, entre 1 y 14 km de distancia, un lunes entre las 6:00 y las 22:00.

OTP saca algunos itinerarios antes de responder: los que caminan mucho o cuestan bastante más que otros, aunque lleguen antes. En 268 de las 2000 consultas (13 %) el que sacó era el que llegaba primero. Por eso la comparación se hace con `--otp-debug` (`debugItineraryFilter: true`): OTP marca esos itinerarios en lugar de borrarlos, y se compara contra todo lo que encontró.

| Diferencia con la llegada de OTP | Consultas |
|---|---|
| Ninguna (al segundo) | 43,6 % |
| hasta 2 s | 89,3 % |
| hasta 10 s | 97,2 % |
| hasta 1 min | 98,7 % |
| hasta 5 min | 99,5 % |

En las 2000 consultas encontramos viaje los dos. Una consulta tarda ~4 ms en la PC; armar el planificador al abrir (unir las paradas a las calles y calcular las caminatas entre paradas) tarda ~260 ms. Desde la versión con alternativas (abajo), las mismas consultas con `routeOptions` tardan ~17 ms en la PC y dan 5 opciones cada una; la primera es la misma hora de llegada que `route()` en las 2000.

Contra lo que OTP *muestra* (con filtros), el 93,6 % llega a ±1 min. La diferencia con la tabla es la de los filtros: a veces damos un viaje que llega antes y OTP no lo muestra porque camina más o hace más trasbordos.

Cómo se llegó acá, con las mismas 2000 consultas:

| Versión | ±1 min | ±5 min |
|---|---|---|
| Caminata en línea recta × 1,287 | 58,6 % | 89,1 % |
| Calles (distancia) | 73,1 % | 90,3 % |
| + arreglo de las caminatas entre paradas (abajo) | 84,1 % | 95,5 % |
| Contra OTP sin filtros | 88,2 % | 96,0 % |
| + las reglas de OTP 2.7 leídas de su código | **98,7 %** | **99,5 %** |

## Cómo camina OTP

Leído del código de OTP 2.7.0 (commit `b001f6a`); `lib/logic/transit/streets.dart` y `raptor.dart` lo copian:

- **Unirse a la calle es gratis.** El tramo recto entre el usuario y la calle más cercana no cuenta (`TemporaryFreeEdge`), ni el de la parada a su calle (`StreetTransitStopLink`).
- **Caminar una calle** toma largo / 1,33 m/s; una escalera, el triple.
- **Girar cuesta tiempo**: (ángulo / 20) / 1,33 segundos en cada intersección, unos 3,4 s en un giro de 90°. OTP compara la dirección al *final* de la calle siguiente con la del *principio* de la anterior, no las direcciones en la esquina; copiamos eso. En una calle sin salida no se paga nada.
- **Semáforo peatonal** (`crossing=traffic_signals` en la esquina): 15 s más.
- **No se puede volver** por la calle por la que se llegó.
- **Calles caminables**: todas las `highway` menos `trunk`, `trunk_link`, `motorway`, `motorway_link` y `motorroad=yes`, y las que no se construyen (`construction`, `proposed`, …). `access=no` las cierra salvo `foot=yes` (o `designated`, `permissive`…); `access=private` no las cierra. También los andenes (`public_transport=platform`).
- **Hasta la primera parada y desde la última** se camina hasta 45 min, y se miran como mucho las 500 paradas más cercanas.
- **Caminatas entre paradas**: hasta 10 min (el `maxTransferDuration` del grafo). De todas las paradas a esa distancia, para cada línea (patrón) se guarda solo la más cercana donde se puede subir; la parada misma cuenta, así que no hay caminata a otra parada de una línea que ya pasa por ahí. Con eso son 35.600 caminatas en vez de 128.000.
- **Trasbordo**: cada bus después del primero necesita 2 min de margen, también en la misma parada.
- **Caminar todo el viaje**: hasta 4 h.

## Alternativas

`routeOptions()` devuelve varias opciones, como OTP. Así funciona:

- Una búsqueda da, para cada vuelta *k* (con *k* buses), la mejor llegada. Una vuelta cuenta solo si llega **antes** que todas las de menos buses: si con un bus se llega a las 8:40, con dos buses solo importa si llega antes de las 8:40.
- Si la caminata de todo el viaje llega antes que los buses, también es una opción (no se listan caminatas que empiecen más tarde).
- Después se vuelve a buscar desde 60 s después del primer bus de la opción que llega más temprano, para tener salidas más tarde. Se repite hasta 6 veces y se queda con 5 opciones sin repetir (mismos buses = misma opción).
- Cada caminata lleva su geometría (la polilínea por las calles, y su distancia en metros). Se calcula solo para las opciones que se devuelven: la búsqueda en sí no la necesita.

En `PlannerLocal` se descartan las opciones que otra supera en las tres cosas que le importan al pasajero: llega antes o igual, con no más buses, y sale más tarde o igual (la salida es la última hora para llegar al primer bus).

## En la app

`PlannerLocal` (`lib/logic/services/local_planner.dart`) es el planificador de la app (modos real y simulado). Con eso:

- **Día.** Lunes a viernes, `weekday`; sábado, `saturday`; domingo, `sunday`. Los feriados de fecha fija (1/1, 1/5, 18/7, 25/8, 25/12) usan el horario de domingo. Carnaval, la Semana de Turismo y los feriados que se mueven no están (habría que agregarlos a mano).
- **Después de medianoche.** Entre las 00:00 y las 03:00 también se busca en el día anterior, desde la hora + 24 h: el último bus del domingo puede salir a las 00:50 del lunes. Las opciones de los dos días se mezclan y se descartan las que otra supera.
- **Forma de los viajes.** Igual que OTP: caminata, espera, bus, caminata; las caminatas de menos de 15 m (un trasbordo en la misma parada) se descartan; el bus sigue la forma GTFS de su patrón entre la parada de subida y la de bajada (un tramo de la forma, cortado en los puntos más cercanos a cada parada); `shapeByLeg` tiene el `shape_id` sin prefijo. Como en OTP, el viaje empieza a la hora en que hay que salir para llegar justo al primer bus (no a la hora pedida), así que no hay espera en la primera parada. Si RAPTOR camina a otra parada y de ahí al destino, para el usuario es una sola caminata.
- **Carga.** Los archivos se abren y el `Router` se arma en un isolate (`compute`), la primera vez que hace falta cada tipo de día; el de hoy, al crear el planificador. Cada tipo de día tiene su propio `Router` y, con él, su copia del grafo de calles (la memoria con dos o tres tipos de día no está medida).

## Por qué todavía difieren

- **Empates al unir el punto a la calle.** Si el punto está casi a la misma distancia de dos calles, nosotros y OTP podemos elegir calles distintas. Las consultas de prueba son puntos al azar, a veces en el medio de una manzana; con direcciones reales pasa menos.
- **Unos metros de más o de menos.** Guardamos las calles con 1 m de precisión y las curvas a menos de 4 m; OTP, al milímetro. Son segundos, pero un bus que sale a los 7 s de llegar a la parada se alcanza o no por eso.
- **El orden de la búsqueda de calles.** OTP guarda, en cada esquina, por qué calle se llegó, y el costo de girar depende de eso; los dos elegimos el camino más corto a cada esquina, pero en casos raros el que es más corto con los giros no es el mismo.

## Un error que encontró la comparación

Al principio, si a una parada se llegaba en bus en una vuelta, una caminata más rápida desde otra parada no podía mejorarla en esa misma vuelta. Pasaba seguido: el bus te deja en una parada, caminás 60 m a otra por la que el mismo bus pasa más tarde, y desde ahí sale el bus siguiente. Con eso perdíamos viajes de 3 buses (11 % llegaban más de 5 min tarde). Ahora cada vuelta guarda aparte la llegada en bus, de donde salen las caminatas, y la mejor llegada. El test "a walk between stops beats a slower bus to the same stop" lo cubre.

## Repetir la medición

Hace falta un OTP 2.7 local y `tool/compare_otp.dart` de la historia de git. Sus opciones:


- `--otp-debug`: pide a OTP todos los itinerarios, también los que filtra.
- `--csv salida.csv`: guarda las consultas y las respuestas de OTP.
- `--reuse salida.csv`: repite la comparación sin volver a consultar a OTP; `--queries salida.csv` hace las mismas consultas a OTP de nuevo.
- `--link`, `--access`, `--detour`: prueban variantes.

## En un teléfono

`lib/main_bench.dart` descarga los archivos, los abre, arma el planificador y hace las mismas 2000 consultas, en modo profile y en un isolate aparte (como la app). Medido el 5/12/2026 en un REDMI Note 15 (MediaTek Helio G99, 6 GB, Android 15), un teléfono de gama media, y en el emulador `bondi_api35` (x86_64, usa el procesador de la PC):

| Paso | Teléfono | Emulador |
|---|---|---|
| Descomprimir los dos archivos (520 KB) | 9 ms | 7 ms |
| Abrir los horarios | 30 ms | 39 ms |
| Abrir las calles | 158 ms | 188 ms |
| Armar el planificador (35.609 caminatas entre paradas) | 502 ms | 526 ms |
| `route()`, la llegada más temprana (2000 consultas) | p50 12,6 ms; p90 15,6; p99 18,0; máx. 33,5 | p50 5,0; p90 7,0; p99 10,0; máx. 14,1 |
| `routeOptions()`, lo que pide la app: 5 opciones con la forma de las caminatas (500 consultas) | p50 39 ms; p90 58; p99 71; máx. 93 | — |
| Memoria del planificador armado | ~50 MB | ~40 MB |

En el teléfono las 2000 consultas dan la misma hora de llegada que en la PC. Abrir y armar tarda ~0,7 s, en segundo plano; una búsqueda con alternativas, ~40 ms.

Para repetirlo: servir una carpeta con `weekday.bin.gz`, `streets.bin.gz` y un `queries.csv` (el `--csv` de `compare_otp.dart`, de la historia de git) con `python -m http.server 8765`, y correr `flutter run --profile -t lib/main_bench.dart`. El emulador llega a la PC en `10.0.2.2`; un teléfono por USB, con `adb reverse tcp:8765 tcp:8765` y `--dart-define=BENCH_URL=http://127.0.0.1:8765`. Los resultados salen en pantalla y en el log.

## Falta

- Hacer las búsquedas en un isolate: `routeOptions` corre en el hilo de la interfaz, y en un teléfono de gama media son 40–90 ms (unos cuadros de animación perdidos al buscar).
- Las caminatas entre paradas guardadas en el archivo, para que abrir la app no se trabe medio segundo (hoy se arman en el isolate).
- Comparar sábado y domingo, y otra muestra de consultas. Las alternativas se miden solo contra la hora de llegada de OTP, no contra la lista que OTP muestra.
- Un solo `Router` compartido por los tipos de día (hoy cada uno lleva su grafo de calles).
- Los feriados que se mueven (Carnaval, Semana de Turismo).
- Servir los archivos (Cloudflare, con firma) y actualizarlos cuando cambia el GTFS.
- El `shape_id` y el cartel son los más comunes del patrón, no los de cada viaje: una línea con dos formas que comparten paradas dibuja una sola.
