// Random origins and destinations in Montevideo, reproducible by seed.
//
// Points fall within 600 m of a random stop, so denser areas get more trips.
// Trip lengths follow what people do: mostly 2 to 8 km, some longer.

import { readFileSync } from 'node:fs';
import { meters } from './recorded.mjs';

export function random(seed) {
  let s = seed | 0;
  return () => {
    s = (s + 0x6d2b79f5) | 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

let stops = null;
function allStops() {
  stops ??= JSON.parse(readFileSync('assets/data/stops.geojson', 'utf8')).features.map(
    (f) => f.geometry.coordinates,
  );
  return stops;
}

export function place(rand) {
  const list = allStops();
  const [lng0, lat0] = list[Math.floor(rand() * list.length)];
  const r = 600 * Math.sqrt(rand());
  const a = 2 * Math.PI * rand();
  return {
    lat: lat0 + (r * Math.sin(a)) / 110540,
    lng: lng0 + (r * Math.cos(a)) / (111320 * Math.cos((lat0 * Math.PI) / 180)),
  };
}

/// [origin, destination, straight-line meters].
export function pair(rand) {
  for (;;) {
    const a = place(rand);
    const b = place(rand);
    const d = meters([a.lng, a.lat], [b.lng, b.lat]);
    const want = 1500 + 9000 * rand() ** 1.6;
    if (Math.abs(d - want) < 1500) return [a, b, d];
  }
}
