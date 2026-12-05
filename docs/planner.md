# Planificador en el teléfono

Un planificador de viajes que corre en la app, sin OTP ni servidor. Usa dos archivos que se generan desde los datos abiertos:

| Archivo | Qué tiene | Tamaño (gzip) |
|---|---|---|
| Horarios de un tipo de día (`weekday.bin`, `saturday.bin`, `sunday.bin`) | paradas, líneas y todos los viajes de ese día, del GTFS de la Intendencia | 175 / 142 / 126 KB |
| Calles (`streets.bin`) | las calles por las que se puede caminar, del recorte de OSM de `backend/otp` | 306 KB |

El código está en `lib/logic/transit/`:

- `timetable.dart`: el formato de los horarios. Los viajes de una línea que paran en las mismas paradas forman un *patrón*; la mayoría de los viajes de un patrón tarda lo mismo entre paradas, así que esos tiempos se guardan una vez y cada viaje es solo "plantilla + hora de salida".
- `streets.dart`: el grafo de calles. Guarda las intersecciones y los puntos necesarios para seguir las curvas a menos de 4 m (Douglas-Peucker), con el largo real de cada tramo. Un punto (el usuario, una parada) se une al tramo más cercano, como hace OTP, y las caminatas salen de un Dijkstra.
- `raptor.dart`: la búsqueda (RAPTOR). En la vuelta *k* encuentra a dónde se llega con *k* buses, recorriendo cada patrón una vez. Devuelve el viaje que llega más temprano, con sus tramos.

## Armar los archivos

```
dart run tool/build_timetable.dart --gtfs <GTFS descomprimido> --out build/timetable
dart run tool/build_streets.dart --osm backend/otp/work/montevideo.osm.pbf --out build/streets.bin
```

Los dos tardan segundos. `build_streets.dart` lee el `.osm.pbf` con un lector propio (no hace falta osmium); necesita el recorte que hace `backend/otp/build-graph.sh`.

## Qué tan parecido es a OTP

`tool/compare_otp.dart` hace las mismas consultas a los dos y compara la hora de llegada más temprana. Medido el 4/12/2026 contra OTP 2.7 con el grafo de `backend/otp`, con 2000 consultas al azar: origen y destino a menos de 300 m de una parada, entre 1 y 14 km de distancia, un lunes entre las 6:00 y las 22:00.

| | Línea recta × 1,287 | Calles |
|---|---|---|
| Llegada a ±1 min de OTP | 58,6 % | **84,1 %** |
| a ±2 min | 75,6 % | **89,4 %** |
| a ±5 min | 89,1 % | **95,5 %** |
| Llegamos más de 5 min después | 2,7 % | 1,5 % |
| Llegamos más de 5 min antes | 8,2 % | 3,0 % |
| Mediana (nuestra llegada − la de OTP) | −17 s | 0 s |

En 6 consultas encontramos viaje y OTP no; en ninguna pasó lo contrario. Una consulta tarda 4–5 ms en la PC. Armar el planificador al abrir (unir las paradas a las calles y calcular las caminatas entre paradas) tarda ~250 ms.

Por qué todavía difieren:

- **Trasbordos al límite.** La mayoría de los casos en que llegamos antes son trasbordos que salen por segundos (en uno, la caminata más la espera mínima de 2 min deja 1 s de margen). Unos metros de diferencia en la caminata deciden si se alcanza el bus, para nosotros y para OTP.
- **Puntos en el medio de una manzana.** Si un punto está casi a la misma distancia de dos calles, nosotros y OTP podemos elegir calles distintas y uno da la vuelta a la manzana. Las consultas de prueba son puntos al azar, así que esto pasa más que con direcciones reales.

Decisiones que salen de esta medición:

- **La unión del punto a la calle cuenta la mitad** (`RouterConfig.link = 0.5`). OTP no la cuenta casi nada: con 0 coincidimos un poco menos y quedamos optimistas (llegamos antes que OTP, mediana −9 s); con 1, 79 % a ±1 min. 0,5 da mediana 0.
- **Se camina hasta 3 km** hasta la primera parada y desde la última (`maxAccess`). OTP camina hasta 45 min; con 2 km perdíamos viajes en los que OTP camina 2,5–3,3 km.
- **Caminatas entre paradas de hasta 800 m**, como los 10 min de `maxTransferDuration` del grafo de OTP.

Para repetir la medición sin volver a consultar a OTP: `--reuse` toma las consultas y las respuestas de OTP de un CSV anterior (`--csv`), y `--link`, `--access` y `--detour` prueban variantes.

## Un error que encontró la comparación

Al principio, si a una parada se llegaba en bus en una vuelta, una caminata más rápida desde otra parada no podía mejorarla en esa misma vuelta. Pasaba seguido: el bus te deja en una parada, caminás 60 m a otra por la que el mismo bus pasa más tarde, y desde ahí sale el bus siguiente. Con eso perdíamos viajes de 3 buses (11 % llegaban más de 5 min tarde; ahora 2 %). Ahora cada vuelta guarda aparte la llegada en bus, de donde salen las caminatas, y la mejor llegada. El test "a walk between stops beats a slower bus to the same stop" lo cubre.

## Falta

- Medirlo en un teléfono (tiempo por consulta, memoria y el armado inicial; en la PC son 250 ms).
- Comparar sábado y domingo, y otra muestra de consultas.
- Alternativas: hoy da un solo viaje, el que llega antes. OTP da varios (menos trasbordos, menos caminata).
- La forma de las caminatas para dibujarlas en el mapa (el Dijkstra ya sabe por dónde va).
- Unir el punto a más de una calle cercana, para que los empates no hagan dar la vuelta a la manzana.
- Servir los archivos (Cloudflare, con firma) y actualizarlos cuando cambia el GTFS.
- Usarlo en la app detrás de `TripPlanner`.
