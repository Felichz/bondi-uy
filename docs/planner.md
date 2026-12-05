# Planificador en el teléfono

Un planificador de viajes que corre en la app, sin OTP ni servidor, y que da los mismos resultados que OTP 2.7 (el que usa `backend/otp`). Usa dos archivos que se generan desde los datos abiertos:

| Archivo | Qué tiene | Tamaño (gzip) |
|---|---|---|
| Horarios de un tipo de día (`weekday.bin`, `saturday.bin`, `sunday.bin`) | paradas, líneas y todos los viajes de ese día, del GTFS de la Intendencia | 175 / 142 / 126 KB |
| Calles (`streets.bin`) | las calles por las que se puede caminar, del recorte de OSM de `backend/otp` | 340 KB |

El código está en `lib/logic/transit/`:

- `timetable.dart`: el formato de los horarios. Los viajes de una línea que paran en las mismas paradas forman un *patrón*; la mayoría de los viajes de un patrón tarda lo mismo entre paradas, así que esos tiempos se guardan una vez y cada viaje es solo "plantilla + hora de salida".
- `streets.dart`: el grafo de calles y las caminatas, calculadas como las calcula OTP (ver abajo).
- `raptor.dart`: la búsqueda (RAPTOR). En la vuelta *k* encuentra a dónde se llega con *k* buses, recorriendo cada patrón una vez. Devuelve el viaje que llega más temprano, con sus tramos.

## Armar los archivos

```
dart run tool/build_timetable.dart --gtfs <GTFS descomprimido> --out build/timetable
dart run tool/build_streets.dart --osm backend/otp/work/montevideo.osm.pbf --out build/streets.bin
```

Los dos tardan segundos. `build_streets.dart` lee el `.osm.pbf` con un lector propio (no hace falta osmium); necesita el recorte que hace `backend/otp/build-graph.sh`.

## Qué tan parecido es a OTP

`tool/compare_otp.dart` hace las mismas consultas a los dos y compara la hora de llegada más temprana. Medido el 4/12/2026 contra OTP 2.7.0 con el grafo de `backend/otp`, con 2000 consultas al azar: origen y destino a menos de 300 m de una parada, entre 1 y 14 km de distancia, un lunes entre las 6:00 y las 22:00.

OTP saca algunos itinerarios antes de responder: los que caminan mucho o cuestan bastante más que otros, aunque lleguen antes. En 268 de las 2000 consultas (13 %) el que sacó era el que llegaba primero. Por eso la comparación se hace con `--otp-debug` (`debugItineraryFilter: true`): OTP marca esos itinerarios en lugar de borrarlos, y se compara contra todo lo que encontró.

| Diferencia con la llegada de OTP | Consultas |
|---|---|
| Ninguna (al segundo) | 43,6 % |
| hasta 2 s | 89,3 % |
| hasta 10 s | 97,2 % |
| hasta 1 min | 98,7 % |
| hasta 5 min | 99,5 % |

En las 2000 consultas encontramos viaje los dos. Una consulta tarda ~5 ms en la PC; armar el planificador al abrir (unir las paradas a las calles y calcular las caminatas entre paradas) tarda ~280 ms.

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

## Por qué todavía difieren

- **Empates al unir el punto a la calle.** Si el punto está casi a la misma distancia de dos calles, nosotros y OTP podemos elegir calles distintas. Las consultas de prueba son puntos al azar, a veces en el medio de una manzana; con direcciones reales pasa menos.
- **Unos metros de más o de menos.** Guardamos las calles con 1 m de precisión y las curvas a menos de 4 m; OTP, al milímetro. Son segundos, pero un bus que sale a los 7 s de llegar a la parada se alcanza o no por eso.
- **El orden de la búsqueda de calles.** OTP guarda, en cada esquina, por qué calle se llegó, y el costo de girar depende de eso; los dos elegimos el camino más corto a cada esquina, pero en casos raros el que es más corto con los giros no es el mismo.

## Un error que encontró la comparación

Al principio, si a una parada se llegaba en bus en una vuelta, una caminata más rápida desde otra parada no podía mejorarla en esa misma vuelta. Pasaba seguido: el bus te deja en una parada, caminás 60 m a otra por la que el mismo bus pasa más tarde, y desde ahí sale el bus siguiente. Con eso perdíamos viajes de 3 buses (11 % llegaban más de 5 min tarde). Ahora cada vuelta guarda aparte la llegada en bus, de donde salen las caminatas, y la mejor llegada. El test "a walk between stops beats a slower bus to the same stop" lo cubre.

## Repetir la medición

- `--otp-debug`: pide a OTP todos los itinerarios, también los que filtra.
- `--csv salida.csv`: guarda las consultas y las respuestas de OTP.
- `--reuse salida.csv`: repite la comparación sin volver a consultar a OTP; `--queries salida.csv` hace las mismas consultas a OTP de nuevo.
- `--link`, `--access`, `--detour`: prueban variantes.

## En el emulador de Android

`lib/main_bench.dart` descarga los archivos, los abre, arma el planificador y hace las mismas 2000 consultas, en modo profile. Medido el 5/12/2026 en el emulador `bondi_api35` (Android 15, x86_64). El emulador usa el procesador de la PC, así que estos tiempos son más cercanos a los de la PC que a los de un teléfono; en un teléfono de gama media hay que esperar entre 2 y 4 veces más.

| Paso | Tiempo |
|---|---|
| Descomprimir los dos archivos (514 KB) | 7 ms |
| Abrir los horarios | 39 ms |
| Abrir las calles | 188 ms |
| Armar el planificador (35.609 caminatas entre paradas) | 526 ms |
| Una consulta, primera pasada | media 6,1 ms; p50 5,5; p90 8,7; p99 20,3; máx. 41,7 ms |
| Una consulta, segunda pasada | media 5,1 ms; p50 5,0; p90 7,0; p99 10,0; máx. 14,1 ms |

Las 2000 consultas dan la misma hora de llegada que en la PC. La memoria del proceso pasa de 240 MB (la app vacía, ya con los archivos descargados) a 275 MB con todo armado y 281 MB después de las consultas: el planificador ocupa unos 40 MB.

Para repetirlo: servir una carpeta con `weekday.bin.gz`, `streets.bin.gz` y un `queries.csv` (el `--csv` de `compare_otp.dart`) con `python -m http.server 8765`, y correr `flutter run --profile -t lib/main_bench.dart`. El emulador llega a la PC en `10.0.2.2`; para un teléfono, `--dart-define=BENCH_URL=http://<ip de la PC>:8765`.

## Falta

- Medirlo en un teléfono real (en el emulador: abrir y armar ~760 ms, ~5 ms por consulta, ~40 MB).
- Armar el planificador en un isolate, o guardar las caminatas entre paradas en el archivo, para que abrir la app no se trabe medio segundo.
- Comparar sábado y domingo, y otra muestra de consultas.
- Alternativas: hoy da un solo viaje, el que llega antes. OTP da varios (menos trasbordos, menos caminata) y filtra; para mostrar lo mismo que OTP habría que copiar también eso.
- La forma de las caminatas para dibujarlas en el mapa (el Dijkstra ya sabe por dónde va).
- Servir los archivos (Cloudflare, con firma) y actualizarlos cuando cambia el GTFS.
- Usarlo en la app detrás de `TripPlanner`.
