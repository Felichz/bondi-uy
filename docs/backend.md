# Backend

La app habla con un solo servidor nuestro, `BACKEND_URL` (`https://api.bondiuy.medanolabs.com`), un Cloudflare Worker en el plan gratis (sin tarjeta). Está desplegado desde el 6/12/2026 y la Intendencia le responde desde Cloudflare: posiciones en vivo y llegadas por parada.

Los viajes ya no pasan por acá: la app los planifica en el teléfono (`docs/planner.md`). OTP en Cloud Run queda como opción (pide tarjeta en Google Cloud) y la app solo lo usa con `--dart-define=PLANNER=otp`; sin `OTP_URL`, `/v1/plan` responde 503 y el cron no hace nada.

```
App ──► api.bondiuy.medanolabs.com (Cloudflare Worker, backend/gateway)
          ├─ GET  /v1/arrivals?stop=   ─► Durable Object "imm" ─► API de la Intendencia (≤ 9 llamadas/min)
          ├─ GET  /v1/buses?lines=     ─┘
          ├─ POST /v1/plan             ─► Cloud Run "otp" (backend/otp), se apaga cuando nadie lo usa
          ├─ GET  /v1/places?q=        ─► Photon (caché de un día)
          └─ GET  /v1/warm, cron       ─► despierta a OTP
```

## Por qué así

**La API de la Intendencia permite 10 llamadas por minuto por aplicación.** Lo dice su portal: no está pensada para que la llamen los teléfonos, sino el backend de cada app. Si cada teléfono la llamara, un solo usuario siguiendo un viaje ya pasaría el límite.

Por eso un único Durable Object (`src/imm.js`) es el único que habla con ella:

- **Cuántas llamadas hace.** Lleva la cuenta de las llamadas del último minuto: 9 como máximo, una queda de margen. Si recibe un 429, espera un minuto.
- **Posiciones.** Pide `/buses` como mucho cada 10 s (la Intendencia guarda esa respuesta 10 s, así que preguntar más seguido no trae nada nuevo). Solo pide las líneas que alguien consultó en los últimos 3 minutos; si son más de 30, pide la flota entera en una sola llamada (~860 KB, 1.687 buses).
- **Pedidos simultáneos.** Si llegan muchos pedidos a la vez, hace una sola llamada. Si nadie usa la app, no hace ninguna.
- **Llegadas.** Las arma con esas posiciones y con el índice de paradas (`src/stops.json`, generado desde `assets/data/stops.geojson`). Los minutos son una estimación: distancia en línea recta × 1,35 a 15 km/h, o la distancia por recorrido que da `upcomingbuses` cuando sobran llamadas. El teléfono decide qué bus viene de verdad, sobre el recorrido de la línea (`BusTracker`).

Lo que da la Intendencia hoy, medido el 4/12/2026:

| Endpoint | Estado |
|---|---|
| `transporteRest/siguientesParada/{parada}` (lo usaba la app) | **403 "Acceso Restringido"** desde el 1/12 (andaba en las grabaciones hasta las 02:00 UTC). No es el código ni el token: es una página del firewall de la Intendencia (BigIP) que dice "limitado por políticas geográficas", igual desde una IP de Uruguay que desde EE. UU., con o sin token y con cualquier User-Agent. La ruta existe (una inventada da 404), así que la cerraron o la rompieron. No se usa más |
| `/api/transportepublico/buses` | 200, 1.687 buses, posiciones de ~1 s, caché de 10 s en su servidor |
| `/buses/busstops/{id}/upcomingbuses?lines=60,141` | 200. Con `lines` repetido da 500; hay que separar con comas. `eta` tiene unidad dudosa; usamos `distance` |
| `/buses/gtfs/static/latest/version.txt` | 200, cambia cuando hay GTFS nuevo |
| Token | Dura 300 s y no tiene refresh token |

Los endpoints de `/api/transportepublico` no tienen ese bloqueo: confirmado el 6/12/2026 con credenciales desde Cloudflare (`/v1/buses` y `/v1/arrivals` responden con datos de hace un segundo).

La Intendencia a veces lista un mismo bus dos veces, con dos variantes de su línea y posiciones a ~100 m (el 50:955 del 142, el 6/12/2026). Las llegadas de una parada se quedan con el registro más cercano, porque el teléfono sigue a cada bus por su id.

Todavía no sabemos qué responde exactamente cuando se pasa el límite: no manda headers de rate limit. El gateway trata cualquier 429 o 5xx como "esperar".

**OTP en Cloud Run** se apaga cuando nadie lo usa: es gratis mientras no haya consultas. Medido en Docker con 2 GB y 2 CPU:

- **Grafo.** El grafo recortado al área metropolitana pesa 44 MB; el de todo Uruguay pesaba 77 MB. Se construye en 37 s.
- **Arranque y memoria.** Arranca en 7 s y usa ~740 MB después de varios viajes.
- **Consultas.** Cada viaje tarda 0,4–1,4 s y devuelve 30–75 KB.

Con 100 usuarios (unos 300 viajes por día) gasta ~18.000 de los 360.000 GiB-s gratis por mes.

Para que no tarde en la primera búsqueda:

- la app pide `/v1/warm` al abrirse y al volver de segundo plano;
- un cron del Worker lo despierta cada 5 minutos de 6:00 a 24:00.

Solo el gateway puede llamarlo: Cloud Run exige un token de Google y el Worker lo firma con la clave de `otp-invoker`.

## Armado (una vez)

Hecho el 6/12/2026: el gateway (paso 4, sin `GCP_SA_KEY` ni `OTP_URL`) y la app (paso 5, `bondi apk` ya compila `BondiUY.apk` con `BACKEND_URL`). Falta el paso 1: el secreto cargado en el Worker es el viejo; al regenerarlo, volver a correr los dos `wrangler secret put`. Los pasos 2 y 3 (Google Cloud) solo hacen falta para volver a tener OTP.

1. **Regenerar el secreto de la Intendencia.** El viejo quedó en commits públicos de `main`. Se hace en https://api.montevideo.gub.uy, en Aplicaciones → Regenerar. Copiarlo a `config/dev.json` (local, fuera de git).
2. **Google Cloud.** Instalar `gcloud`, entrar con `gcloud auth login` y dar de alta la tarjeta en un billing account. Después:
   ```
   PROJECT=bondiuy-otp BILLING=XXXXXX-XXXXXX-XXXXXX bash backend/otp/setup-gcp.sh
   ```
   Crea el proyecto, el registro de imágenes, dos cuentas de servicio con sus claves en `backend/otp/keys/` y una alerta de presupuesto de US$1.
3. **GitHub** (`Felichz/bondi-uy` → Settings → Secrets and variables → Actions):
   - variable `GCP_PROJECT`;
   - secrets `GCP_SA_KEY` (`keys/deployer.json`), `MVD_CLIENT_ID` y `MVD_CLIENT_SECRET`.

   Después, correr el workflow **otp** a mano (Actions → otp → Run). Al terminar, `gcloud run services describe otp --region southamerica-east1 --format 'value(status.url)'` da la URL.
4. **Gateway**, desde `backend/gateway`, en la cuenta studio de Cloudflare:
   ```
   npx wrangler secret put MVD_CLIENT_ID
   npx wrangler secret put MVD_CLIENT_SECRET
   npx wrangler secret put GCP_SA_KEY < ../otp/keys/invoker.json
   ```
   Poner la URL de Cloud Run en `OTP_URL` (`wrangler.jsonc`) y correr `npm run deploy`. Borrar `backend/otp/keys/`.
5. **App:** `--dart-define=BACKEND_URL=https://api.bondiuy.medanolabs.com`. Ya no lleva credenciales de la Intendencia ni token de Mapbox.

Mientras tanto el workflow `otp` no hace nada: corre solo si existe `GCP_PROJECT`.

## Todos los días

El workflow `otp` corre a las 7:00 y lee `version.txt`:

- si el GTFS es el mismo, no hace nada;
- si cambió, recorta el OSM, construye el grafo, arma la imagen, la despliega en Cloud Run y borra las imágenes viejas (quedan 2).

## En local

- **OTP:** `bash backend/otp/build-graph.sh` (o en Docker, como en `scripts/`), y después `docker build -t bondi-otp backend/otp` y `docker run -p 8091:8080 bondi-otp`.
- **Gateway:** en `backend/gateway`, crear `.dev.vars` con `MVD_CLIENT_ID`, `MVD_CLIENT_SECRET` y `OTP_URL=http://localhost:8091`, y correr `npm run dev` (puerto 8787).
- **App en el emulador:** `--dart-define=BACKEND_URL=http://10.0.2.2:8787`.
- **Tests:**
  - `npm test` en `backend/gateway`: presupuesto de llamadas, llegadas y validación;
  - `flutter test test/logic/backend_test.dart`: la app contra el backend, incluido que la consulta de OTP sea la misma en los dos lados.
- **Estado del Durable Object:** `GET /v1/stats` muestra las llamadas del último minuto, la edad de la flota y las líneas activas.

## Cuánta memoria necesita OTP

Medido el 4/12/2026 en la PC (Java 21, el mismo grafo y 15 viajes reales por prueba). "Mínimo" es el heap más chico con el que los 15 viajes salen bien.

| Configuración | Grafo | Heap mínimo | Memoria del proceso | Más lento |
|---|---|---|---|---|
| Recorte del OSM, opciones por defecto | 44 MB | 384 MB | 554 MB | 2,9 s |
| + `maxTransferDuration` de 10 min y sin áreas ni entradas de subte (`build-config.json`) | **24,8 MB** | ~320 MB | ~445 MB (con el JVM afinado) | 7 s |
| + GTFS solo del servicio de semana (17.016 de 37.500 viajes) | 20,4 MB | 256 MB | 384 MB | 5,6 s |

- **Las dos primeras filas dan los mismos resultados.** Mismas cantidades de itinerarios, mismos tiempos, misma caminata y mismas líneas en 5 consultas distintas. Por eso `build-config.json` ya las trae.
- **JVM afinado** (el de la segunda y la tercera fila): `-XX:+UseSerialGC -XX:TieredStopAtLevel=1 -XX:ReservedCodeCacheSize=24m -XX:MaxMetaspaceSize=72m -Xss256k -XX:CICompilerCount=1 -XX:-UsePerfData -XX:MinHeapFreeRatio=10 -XX:MaxHeapFreeRatio=20`. Ahorra memoria pero es más lento (solo el compilador C1), así que el `Dockerfile` de Cloud Run **no** lo usa: con 2 GiB sobra y rinde mejor.
- **El grafo de un solo día** no se logra con `transitServiceStart` y `transitServiceEnd`: OTP guarda todos los viajes igual. Hay que filtrar el GTFS (`trips.txt` y `stop_times.txt`). Solo tiene sentido si OTP corre en el teléfono, con un paquete por tipo de día.
- **Debajo de unos 250 MB de heap** empieza a fallar: 192 MB carga el grafo pero falla 3 de cada 15 viajes, y con 128 MB no arranca.
- **Qué pesa:** las calles son poco (70.791 nodos). El resto es el GTFS de 2,2 millones de paradas-horario y lo que OTP arma al arrancar (índices, servidor HTTP, JVM).

## Límites y cuándo crecer

| Pieza | Gratis | Con 100 usuarios | Cuándo pagar |
|---|---|---|---|
| Workers | 100.000 pedidos por día | ~27.000 | ~1.000 usuarios: Workers Paid, US$5/mes |
| Durable Object | 100.000 pedidos por día | uno por pedido que no sale de la caché | ídem |
| Cloud Run | 2 M de pedidos y 360.000 GiB-s por mes | ~9.000 viajes, ~18.000 GiB-s | ~10.000 usuarios, o si se quiere OTP siempre prendido |
| Intendencia | 10 llamadas por minuto | ≤ 9 | Nunca crece con los usuarios; para más, escribir a pci@imm.gub.uy |

## Pendiente

- **Búsqueda de direcciones.** Photon de komoot es de uso justo: el gateway le pone caché, pero para producción conviene un índice propio de calles y números (D1 o dentro de la app).
- **Plan gratis de Workers.** Tiene 10 ms de CPU por pedido. Procesar la flota entera (~4 ms en la laptop) puede pasarse con más de 30 líneas activas. Hay que mirarlo en `/v1/stats` y en los logs al desplegar.
- **Calibrar las estimaciones.** Las llegadas (15 km/h, desvío × 1,35) hay que compararlas con viajes reales.
