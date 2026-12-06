# Backend

La app habla con un solo servidor nuestro, `BACKEND_URL` (`https://api.bondiuy.medanolabs.com`), un Cloudflare Worker en el plan gratis (sin tarjeta). Está desplegado desde el 6/12/2026 y la Intendencia le responde desde Cloudflare: posiciones en vivo y llegadas por parada.

Los viajes no pasan por acá: la app los planifica en el teléfono (`docs/planner.md`). Antes los planificaba OpenTripPlanner, pensado para Cloud Run (pedía tarjeta en Google Cloud); se borró el 6/12/2026 y está en la historia de git (`backend/otp`, `.github/workflows/otp.yml`, `/v1/plan` del gateway).

```
App ──► api.bondiuy.medanolabs.com (Cloudflare Worker, backend/gateway)
          ├─ GET  /v1/arrivals?stop=   ─► Durable Object "imm" ─► API de la Intendencia (≤ 9 llamadas/min)
          ├─ GET  /v1/buses?lines=     ─┘
          └─ GET  /v1/places?q=        ─► Photon (caché de un día)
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

## Armado (una vez)

Hecho el 6/12/2026: el gateway (paso 2) y la app (paso 3, `bondi apk` compila las APK con `BACKEND_URL`). Falta el paso 1: el secreto cargado en el Worker es el viejo; al regenerarlo, volver a correr los dos `wrangler secret put`.

1. **Regenerar el secreto de la Intendencia.** El viejo quedó en commits públicos de `main`. Se hace en https://api.montevideo.gub.uy, en Aplicaciones → Regenerar. Copiarlo a `config/dev.json` (local, fuera de git).
2. **Gateway**, desde `backend/gateway`, en la cuenta studio de Cloudflare:
   ```
   npx wrangler secret put MVD_CLIENT_ID
   npx wrangler secret put MVD_CLIENT_SECRET
   ```
   Y después `npm run deploy`.
3. **App:** `--dart-define=BACKEND_URL=https://api.bondiuy.medanolabs.com`. Ya no lleva credenciales de la Intendencia ni token de Mapbox.

## En local

- **Gateway:** en `backend/gateway`, crear `.dev.vars` con `MVD_CLIENT_ID` y `MVD_CLIENT_SECRET`, y correr `npm run dev` (puerto 8787).
- **App en el emulador:** `--dart-define=BACKEND_URL=http://10.0.2.2:8787`.
- **Tests:**
  - `npm test` en `backend/gateway`: presupuesto de llamadas, llegadas y líneas;
  - `flutter test test/logic/backend_test.dart`: la app contra el backend.
- **Estado del Durable Object:** `GET /v1/stats` muestra las llamadas del último minuto, la edad de la flota y las líneas activas.

## Límites y cuándo crecer

| Pieza | Gratis | Con 100 usuarios | Cuándo pagar |
|---|---|---|---|
| Workers | 100.000 pedidos por día | ~27.000 | ~1.000 usuarios: Workers Paid, US$5/mes |
| Durable Object | 100.000 pedidos por día | uno por pedido que no sale de la caché | ídem |
| Intendencia | 10 llamadas por minuto | ≤ 9 | Nunca crece con los usuarios; para más, escribir a pci@imm.gub.uy |

## Pendiente

- **Búsqueda de direcciones.** Photon de komoot es de uso justo: el gateway le pone caché, pero para producción conviene un índice propio de calles y números (D1 o dentro de la app).
- **Plan gratis de Workers.** Tiene 10 ms de CPU por pedido. Procesar la flota entera (~4 ms en la laptop) puede pasarse con más de 30 líneas activas. Hay que mirarlo en `/v1/stats` y en los logs al desplegar.
- **Calibrar las estimaciones.** Las llegadas (15 km/h, desvío × 1,35) hay que compararlas con viajes reales.
