// Records real OTP plans for random trips into a test fixture, so the
// recommender is tested on what OTP really returns, not on hand-made options.
//
//   node scripts/sim/record_plans.mjs [--n 150] [--seed 7] [--out test/fixtures/otp_plans_random.json]
//
// Needs the local OTP (see README). The query is the app's (lib/logic/services/
// otp.dart) without leg geometry and intermediate stops, to keep the file
// small: the app falls back to a straight leg, which the recommender does not
// look at.

import { writeFileSync } from 'node:fs';
import { random, pair } from './places.mjs';

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i > 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback;
}
const n = Number(arg('n', '150'));
const rand = random(Number(arg('seed', '7')));
const out = arg('out', 'test/fixtures/otp_plans_random.json');
const otp = 'http://localhost:8080/otp/routers/default/index/graphql';

const query = `query Plan($fromLat: Float!, $fromLon: Float!, $toLat: Float!, $toLon: Float!,
           $date: String!, $time: String!, $n: Int!) {
  plan(from: {lat: $fromLat, lon: $fromLon}, to: {lat: $toLat, lon: $toLon},
       date: $date, time: $time, numItineraries: $n,
       transportModes: [{mode: WALK}, {mode: TRANSIT}]) {
    itineraries {
      startTime endTime duration walkDistance
      legs {
        mode startTime endTime duration distance headsign
        from { name lat lon stop { gtfsId name } }
        to { name lat lon stop { gtfsId name } }
        route { shortName }
        trip { tripHeadsign shapeId }
      }
    }
  }
}`;

// A weekday rush hour, a weekday afternoon and a Sunday night.
const moments = [
  ['2026-11-30', '08:15:00'],
  ['2026-12-01', '17:40:00'],
  ['2026-11-29', '21:30:00'],
];

const plans = [];
for (let k = 0; k < n; k++) {
  const [from, to, d] = pair(rand);
  const [date, time] = moments[k % moments.length];
  const resp = await fetch(otp, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      query,
      variables: { fromLat: from.lat, fromLon: from.lng, toLat: to.lat, toLon: to.lng, date, time, n: 8 },
    }),
  });
  const json = await resp.json();
  if (json.errors) throw new Error(JSON.stringify(json.errors).slice(0, 300));
  const r = (x) => Math.round(x * 1e6) / 1e6;
  plans.push({
    from: [r(from.lat), r(from.lng)],
    to: [r(to.lat), r(to.lng)],
    meters: Math.round(d),
    date,
    time,
    data: json.data,
  });
}
writeFileSync(
  out,
  JSON.stringify({
    about:
      'Real OTP plans (local OTP 2.7, Montevideo GTFS) for random trips; made by scripts/sim/record_plans.mjs.',
    plans,
  }),
);
console.log(`${plans.length} plans into ${out}`);
