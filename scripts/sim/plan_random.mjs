// Prototype of the random-trip generator: random origin and destination in
// Montevideo, planned with the local OTP at a moment covered by the
// recordings, and each bus leg matched to the real vehicle that passed by the
// boarding stop (from recordings/, see scripts/record_buses.mjs).
//
//   node scripts/sim/plan_random.mjs [--n 20] [--seed 1] [--otp http://localhost:8080]
//
// Prints one line per trip: what OTP planned, and what the street did.

import { readFileSync } from 'node:fs';
import { loadPositions, passesByStop, meters } from './recorded.mjs';

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i > 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback;
}
const n = Number(arg('n', '20'));
let seed = Number(arg('seed', '1'));
const otp = `${arg('otp', 'http://localhost:8080')}/otp/routers/default/index/graphql`;

// Small deterministic PRNG, so a failing trip can be generated again.
function rand() {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

const stops = JSON.parse(readFileSync('assets/data/stops.geojson', 'utf8')).features.map((f) => ({
  id: f.properties.stop_id,
  lng: f.geometry.coordinates[0],
  lat: f.geometry.coordinates[1],
}));

// Where people are: 80% within 800 m of a random stop (so denser areas get
// more trips), 20% anywhere in the department's urban box, kept only if some
// stop is within 3 km (not in the river or in the fields).
const box = { lat: [-34.93, -34.75], lng: [-56.32, -56.03] };
function place() {
  for (;;) {
    let lat, lng;
    if (rand() < 0.8) {
      const s = stops[Math.floor(rand() * stops.length)];
      const r = 800 * Math.sqrt(rand());
      const a = 2 * Math.PI * rand();
      lat = s.lat + (r * Math.sin(a)) / 110540;
      lng = s.lng + (r * Math.cos(a)) / (111320 * Math.cos((s.lat * Math.PI) / 180));
    } else {
      lat = box.lat[0] + rand() * (box.lat[1] - box.lat[0]);
      lng = box.lng[0] + rand() * (box.lng[1] - box.lng[0]);
    }
    const near = stops.reduce((m, s) => Math.min(m, meters([lng, lat], [s.lng, s.lat])), Infinity);
    if (near < 3000) return { lat, lng, near };
  }
}

const query = `query Plan($fromLat: Float!, $fromLon: Float!, $toLat: Float!, $toLon: Float!,
  $date: String!, $time: String!) {
  plan(from: {lat: $fromLat, lon: $fromLon}, to: {lat: $toLat, lon: $toLon},
       date: $date, time: $time, numItineraries: 5,
       transportModes: [{mode: WALK}, {mode: TRANSIT}]) {
    itineraries { startTime endTime walkDistance
      legs { mode startTime endTime route { shortName } trip { shapeId }
             from { stop { gtfsId name lat lon } } to { stop { gtfsId name } } } }
  }
}`;

async function plan(from, to, when) {
  // Montevideo wall clock (UTC-3, no daylight saving time).
  const local = new Date(when - 3 * 3600_000).toISOString();
  const resp = await fetch(otp, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      query,
      variables: {
        fromLat: from.lat,
        fromLon: from.lng,
        toLat: to.lat,
        toLon: to.lng,
        date: local.slice(0, 10),
        time: local.slice(11, 19),
      },
    }),
  });
  const json = await resp.json();
  return json.data?.plan?.itineraries ?? [];
}

const { positions, from: recFrom, to: recTo } = loadPositions('recordings');
console.log(
  `Recorded positions: ${new Date(recFrom).toLocaleTimeString()} to ${new Date(recTo).toLocaleTimeString()}, ` +
    `${positions.size} variants.`,
);
const hhmm = (ms) => new Date(ms - 3 * 3600_000).toISOString().slice(11, 16);

const tally = { trips: 0, noPlan: 0, walkOnly: 0, legs: 0, matched: 0, absent: 0, noVariant: 0, delays: [] };
for (let k = 0; k < n; k++) {
  const from = place();
  const to = place();
  // Leave early enough that the whole trip fits in the recording.
  const when = recFrom + rand() * Math.max(0, recTo - recFrom - 75 * 60_000);
  const its = await plan(from, to, when);
  tally.trips++;
  const head = `#${k + 1} ${hhmm(when)} (${from.lat.toFixed(4)},${from.lng.toFixed(4)})→(${to.lat.toFixed(4)},${to.lng.toFixed(4)}) ${(meters([from.lng, from.lat], [to.lng, to.lat]) / 1000).toFixed(1)} km`;
  if (!its.length) {
    tally.noPlan++;
    console.log(`${head}: no plan`);
    continue;
  }
  // OTP lists the walk-only option first; a person takes the bus if there is one.
  const it = its.find((x) => x.legs.some((l) => l.mode === 'BUS')) ?? its[0];
  const buses = it.legs.filter((l) => l.mode === 'BUS');
  if (!buses.length) {
    tally.walkOnly++;
    console.log(`${head}: walk only, ${Math.round(it.walkDistance)} m`);
    continue;
  }
  const parts = [];
  for (const l of buses) {
    tally.legs++;
    const variant = l.trip.shapeId.split(':').pop();
    const stop = l.from.stop;
    const passes = passesByStop(positions, variant, [stop.lon, stop.lat]);
    const what = `${l.route.shortName}@${stop.gtfsId.split(':').pop()} ${hhmm(l.startTime)}`;
    if (!positions.has(variant)) {
      tally.noVariant++;
      parts.push(`${what} → variant ${variant} never in the feed`);
      continue;
    }
    // The real bus for this leg: the first one passing from 2 min before the
    // planned time on (the user is at the stop by then).
    const real = passes.find((p) => p.at >= l.startTime - 2 * 60_000 && p.at <= l.startTime + 40 * 60_000);
    if (!real) {
      tally.absent++;
      parts.push(`${what} → no bus of that variant passed (${passes.length} passes in the recording)`);
      continue;
    }
    tally.matched++;
    const delay = (real.at - l.startTime) / 60_000;
    tally.delays.push(delay);
    parts.push(
      `${what} → bus ${real.vehicle} passed ${hhmm(real.at)} (${delay >= 0 ? '+' : ''}${delay.toFixed(1)} min, at ${real.distance.toFixed(0)} m)`,
    );
  }
  console.log(`${head}: ${parts.join(' | ')}`);
}

const d = tally.delays.sort((a, b) => a - b);
const q = (f) => (d.length ? d[Math.min(d.length - 1, Math.floor(d.length * f))].toFixed(1) : '-');
console.log(
  `\n${tally.trips} trips: ${tally.noPlan} without plan, ${tally.walkOnly} walk only. ` +
    `${tally.legs} bus legs: ${tally.matched} matched to a real bus, ${tally.absent} with no bus, ` +
    `${tally.noVariant} with a variant never seen.`,
);
console.log(`Real minus planned (min): p10 ${q(0.1)}  p50 ${q(0.5)}  p90 ${q(0.9)}`);
