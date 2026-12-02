// How often do random trips have options that win on different criteria
// (arrives first / fewer transfers / less walking)? And does OTP's default
// query even return the "direct, but walk to a farther stop" option, or does
// it only show up when asked with a high transfer penalty?
//
//   node scripts/sim/tradeoffs.mjs [--n 100] [--seed 3]

import { readFileSync } from 'node:fs';
import { meters } from './recorded.mjs';

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i > 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback;
}
const n = Number(arg('n', '100'));
let seed = Number(arg('seed', '3'));
const otp = 'http://localhost:8080/otp/routers/default/index/graphql';
function rand() {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const stops = JSON.parse(readFileSync('assets/data/stops.geojson', 'utf8')).features.map((f) => f.geometry.coordinates);
function place() {
  const [lng0, lat0] = stops[Math.floor(rand() * stops.length)];
  const r = 600 * Math.sqrt(rand());
  const a = 2 * Math.PI * rand();
  return { lat: lat0 + (r * Math.sin(a)) / 110540, lng: lng0 + (r * Math.cos(a)) / 92000 };
}
// Trip lengths people actually make: mostly 2-8 km.
function pair() {
  for (;;) {
    const a = place();
    const b = place();
    const d = meters([a.lng, a.lat], [b.lng, b.lat]);
    const want = 1500 + 9000 * rand() ** 1.6;
    if (Math.abs(d - want) < 1500) return [a, b, d];
  }
}

const query = (extra) => `query($fromLat: Float!, $fromLon: Float!, $toLat: Float!, $toLon: Float!) {
  plan(from: {lat: $fromLat, lon: $fromLon}, to: {lat: $toLat, lon: $toLon},
       date: "2026-11-30", time: "08:15:00", numItineraries: 8, ${extra}
       transportModes: [{mode: WALK}, {mode: TRANSIT}]) {
    itineraries { startTime endTime walkDistance
      legs { mode route { shortName } from { stop { gtfsId } } to { stop { gtfsId } } } }
  }
}`;
async function plan(a, b, extra = '') {
  const r = await fetch(otp, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ query: query(extra), variables: { fromLat: a.lat, fromLon: a.lng, toLat: b.lat, toLon: b.lng } }),
  });
  const j = await r.json();
  if (j.errors) throw new Error(JSON.stringify(j.errors).slice(0, 300));
  return (j.data?.plan?.itineraries ?? [])
    .map((it) => {
      const buses = it.legs.filter((l) => l.mode === 'BUS');
      return {
        sig: buses.map((l) => `${l.route.shortName}@${l.from.stop.gtfsId}>${l.to.stop.gtfsId}`).join('|') || 'walk',
        lines: buses.map((l) => l.route.shortName).join('+') || 'walk',
        start: it.startTime,
        end: it.endTime,
        walk: it.walkDistance,
        transfers: Math.max(0, buses.length - 1),
        buses: buses.length,
      };
    })
    .filter((o) => o.buses > 0);
}
// Same combination at several times: keep the one that arrives first (as the app does).
function dedupe(list) {
  const by = new Map();
  for (const o of list) if (!by.has(o.sig) || o.end < by.get(o.sig).end) by.set(o.sig, o);
  return [...by.values()];
}
// Options nobody would pick: another one is at least as good on all three
// criteria (arrival with a 2 min tolerance, transfers, walk with 150 m) and better on one.
function frontier(list) {
  const worse = (a, b) =>
    b.end <= a.end + 120_000 && b.transfers <= a.transfers && b.walk <= a.walk + 150 &&
    (b.end < a.end - 120_000 || b.transfers < a.transfers || b.walk < a.walk - 150);
  return list.filter((a) => !list.some((b) => b !== a && worse(a, b)));
}

const t = { trips: 0, none: 0, one: 0, two: 0, more: 0, directHidden: 0, directShown: 0, fastIsTransfer: 0 };
const examples = [];
for (let k = 0; k < n; k++) {
  const [a, b, d] = pair();
  const base = dedupe(await plan(a, b));
  if (!base.length) {
    t.none++;
    continue;
  }
  t.trips++;
  const f = frontier(base);
  if (f.length === 1) t.one++;
  else if (f.length === 2) t.two++;
  else t.more++;
  const fastest = base.reduce((m, o) => (o.end < m.end ? o : m));
  const hasDirect = base.some((o) => o.buses === 1);
  if (fastest.transfers > 0) {
    t.fastIsTransfer++;
    if (hasDirect) t.directShown++;
    else {
      // Ask OTP again, now for options without transfers.
      const direct = dedupe(await plan(a, b, 'transferPenalty: 1800,')).filter((o) => o.buses === 1);
      if (direct.length) {
        t.directHidden++;
        const o = direct.reduce((m, x) => (x.end < m.end ? x : m));
        if (examples.length < 6) {
          examples.push(
            `${(d / 1000).toFixed(1)} km: fastest ${fastest.lines} arrives ${new Date(fastest.end).toISOString().slice(11, 16)}Z, walk ${Math.round(fastest.walk)} m` +
              ` | direct ${o.lines} arrives ${new Date(o.end).toISOString().slice(11, 16)}Z (+${Math.round((o.end - fastest.end) / 60000)} min), walk ${Math.round(o.walk)} m`,
          );
        }
      }
    }
  }
  if (f.length >= 2 && examples.length < 12) {
    examples.push(
      `${(d / 1000).toFixed(1)} km, ${f.length} real choices: ` +
        f.map((o) => `${o.lines} ${new Date(o.end).toISOString().slice(11, 16)}Z ${o.transfers}T ${Math.round(o.walk)}m`).join(' / '),
    );
  }
}
console.log(`${t.trips} trips with a bus option (${t.none} without), Monday 8:15.`);
console.log(`Real choices (options that win on some criterion): 1 → ${t.one}, 2 → ${t.two}, 3+ → ${t.more}`);
console.log(
  `Fastest option needs a transfer: ${t.fastIsTransfer}. A direct one was among the options: ${t.directShown}; ` +
    `hidden, found only asking again: ${t.directHidden}.`,
);
console.log('\nExamples:');
for (const e of examples) console.log('  ' + e);
