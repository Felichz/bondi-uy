# BondiUY

[![CI](https://github.com/Felichz/bondi-uy/actions/workflows/ci.yml/badge.svg)](https://github.com/Felichz/bondi-uy/actions/workflows/ci.yml)

A Flutter app (Android and web) for bus trips across Montevideo, designed "grandma first": it recommends one option,
shows the trip on a map (light or dark), and advances through the steps on its own using the GPS: walk, wait for the
live bus, ride, walk, arrive.

**[Try the demo](https://bondiuy.medanolabs.com)** · **[Download for Android](https://github.com/Felichz/bondi-uy/releases/latest)** · **[Case study](https://felix.medanolabs.com/work/bondiuy/)** · **Author: [Felix Andersson](https://felix.medanolabs.com)**

Product and vision: [PRODUCT.md](PRODUCT.md) · Visual language: [DESIGN.md](DESIGN.md) ·
Flows: [docs/flujos/flujo-principal](docs/flujos/flujo-principal/1-flujo-de-usuario.txt)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/01-wait-dark.webp">
  <img src="docs/readme/01-wait-light.webp" width="100%" alt="BondiUY, screenshot on a phone. The bus trip, one step at a time. BondiUY plans a trip across Montevideo, follows the bus you are waiting for and tells you when to board and when to get off.">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/02-trip-dark.webp">
  <img src="docs/readme/02-trip-light.webp" width="100%" alt="BondiUY, three phone screenshots. From the map to your stop. The demo replays trips recorded from the real network, so it needs no GPS and no server. 1, Pick where you’re going. 2, Choose a trip. 3, Ride, and get off at the right stop.">
</picture>

## Accessibility

With a screen reader on, each step of the trip is one heading that is read out when it changes; the bus minutes, the
stops left and the arrival are live regions, and street abbreviations are said in full ("Rbla" as "Rambla"). Every
text color is kept at 4.5:1 or more on every background of all seven styles, light and dark, and the layout holds at
200% text. `test/ui/a11y_test.dart` walks the whole trip in four style and text-size combinations and fails on an
unnamed control, a target under 48 dp, low contrast or a cut line. Settings has an Accessibility
section on top of the phone's own: text size, bold, high contrast (7:1), reduce motion, vibration, and
a warning 2 or 3 stops before yours. What was done and what is left:
[docs/accesibilidad.md](docs/accesibilidad.md); the research behind it: [docs/a11y-investigacion.md](docs/a11y-investigacion.md).

## Architecture

```
lib/
  contract/   the ONLY point of contact between the UI and the logic
    app_state.dart      state (explore / options / trip phases), raw data
    app_actions.dart    the user's intents
    providers.dart      appStateProvider + appActionsProvider (the root wires them)
  logic/      data and rules: knows no widgets, maps, colors or copy
    app_controller.dart      implements AppActions
    trip/trip_navigator.dart  finds the current step from the GPS (pure, deterministic)
    trip/bus_tracker.dart     live bus, and its approach along the GTFS shape
    trip/recommender.dart     deduplicates the options and picks the recommended one
    transit/     the trip planner that runs on the phone (RAPTOR over timetable and street packs)
    services/    planners (on the phone, or OTP), Montevideo's bus API, geocoding (Photon/Mapbox), GPS, GTFS
    simulation/  a simulated world (synthetic GPS and buses) and recorded sources
  ui/         presentation: formats, animates, draws the map, decides the camera
    map/        the app's own map renderer (OSM vector tiles, light and dark)
    theme/       colors, material (sheets), badges, theme preference
    explore/ search/ options/ trip/   panels per phase
  main.dart   composition root
```

Rules:

- The UI only reads `AppState` and calls `AppActions`; it never imports `lib/logic`.
- The logic sends numbers, enums and proper names, never presentation text.
- Mapbox, the map and the camera belong to the UI.

## Run the app

Requirements: Flutter 3.29, the Android SDK and JDK 21.

```bash
flutter run -d emulator-5554 --dart-define=BONDI_MODO=simulado
```

| `BONDI_MODO` | Planning | GPS and buses | Network |
|---|---|---|---|
| `real` (default on a phone) | on the phone (`assets/planner/`); OTP with `--dart-define=PLANNER=otp` | the phone + Montevideo's buses, through our backend | yes |
| `demo` (default on the web) | 5 real trips recorded from Malvín (`assets/demo/`) | simulated, 1× to 30× | map tiles only |
| `simulado` | on the phone, like `real` | move on their own (6×) along real streets and shapes; a long press on the map puts you there | yes |
| `grabado` | a recorded OTP plan (Saldanha da Gama → Plaza Independencia) | simulated | map tiles only |

In `real` mode trips are planned on the phone: the day's timetable and the walkable streets of Montevideo ship
with the app (about 820 KB), and a RAPTOR search gives the same earliest arrival as OpenTripPlanner 2.7 within a
minute in 98.7% of 2000 test trips, in about 5 ms per search. How it works and how it was measured:
[docs/planner.md](docs/planner.md).

The live buses and the address search go through our backend, `BACKEND_URL` (`backend/`,
[docs/backend.md](docs/backend.md)): it holds the city's credentials and its limit of 10 calls per minute, so the app
carries no keys. Copy `config/dev.example.json` to `config/dev.json` and run with
`--dart-define-from-file=config/dev.json`. Without `BACKEND_URL` the app uses public Photon and shows no live buses
(the published `BondiUY.apk` is built this way for now).

### The public demo (web and APKs)

The demo needs no server of its own: the trips were planned with a local OTP and recorded
(`tool/capture_trip.dart`), and the user and the buses are simulated. English and Spanish (from the device,
`?lang=en|es` on the web, or the ES/EN button).

```bash
scripts/bondi.ps1 web                       # build/web, the public demo at bondiuy.medanolabs.com
npm run deploy                              # builds build/web and publishes it (Cloudflare Worker, wrangler.jsonc)
scripts/bondi.ps1 web -Base /apps/bondiuy/  # to embed it in the portfolio
scripts/bondi.ps1 apk                       # dist/BondiUY-demo.apk and dist/BondiUY.apk (real mode), attached to each GitHub release
```

On a wide screen the web shows the app inside a phone, with a presentation beside it; `?marco=0` shows it full
screen (for iframes).

### Local OTP server

The app no longer needs OTP to plan trips; it is used to compare against (`tool/compare_otp.dart`) and with
`--dart-define=PLANNER=otp`. `backend/otp` has a graph cut to the metropolitan area (docs/backend.md).
For development, OTP 2.7 with Montevideo's GTFS and the OSM extract of Uruguay, in a folder of its own:

```bash
java -Xmx6G -jar otp-shaded-2.7.0.jar --build --save .
```

```bash
java -Xmx3G -jar otp-shaded-2.7.0.jar --load --serve .
```

The emulator reaches it at `http://10.0.2.2:8080` (the default). On a physical phone, use
`--dart-define=OTP_URL=http://<your-pc-ip>:8080/otp/routers/default/index/graphql`.

## Tests

```bash
flutter test
```

See [docs/testing/README.md](docs/testing/README.md): the logic against real recorded data, and the
whole app headless (map included, light and dark) with screenshots in `build/capturas/`.

## Tools

- `tool/capture_trip.dart`: records an OTP trip and real bus polls from the city as a fixture.
- `tool/generate_shapes_geojson.dart`: GTFS shapes → `assets/data/shapes.geojson`.
- `tool/generar_paradas_geojson.py`: GTFS stops and lines → `assets/data/stops.geojson`.
- `tool/generar_iconos.py`: Android and web icons.

## License

[MIT](LICENSE). Map data © OpenStreetMap contributors (via OpenFreeMap); bus data from the Intendencia de Montevideo.
