// Reads the recordings of scripts/record_buses.mjs and measures what a test
// world built from them must reproduce: how old positions arrive, how long
// buses vanish from the feed, impossible jumps, and how the reported speed
// compares with the movement between polls.
//
//   node scripts/analyze_buses.mjs [recordings]

import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync, constants } from 'node:zlib';

const dir = process.argv[2] ?? 'recordings';

// A file cut by a killed recorder still reads up to its last full line.
function readLines(file) {
  const text = gunzipSync(readFileSync(file), { finishFlush: constants.Z_SYNC_FLUSH }).toString();
  const out = [];
  for (const l of text.split('\n')) {
    if (!l.trim()) continue;
    try {
      out.push(JSON.parse(l));
    } catch {
      // The cut line at the end.
    }
  }
  return out;
}

const files = readdirSync(dir).filter((f) => f.endsWith('.jsonl.gz')).sort();
const polls = files.filter((f) => f.startsWith('buses_')).flatMap((f) => readLines(join(dir, f)));
const arrivalPolls = files
  .filter((f) => f.startsWith('arrivals_'))
  .flatMap((f) => readLines(join(dir, f)));
polls.sort((a, b) => Date.parse(a.t) - Date.parse(b.t));

const meters = ([lng1, lat1], [lng2, lat2]) =>
  Math.hypot((lng1 - lng2) * 111320 * Math.cos((lat1 * Math.PI) / 180), (lat1 - lat2) * 110540);
const parseTs = (s) => Date.parse(s.replace(/([+-]\d\d)$/, '$1:00'));
const q = (a, f) => (a.length ? a[Math.min(a.length - 1, Math.floor(a.length * f))] : NaN);
const sorted = (a) => [...a].sort((x, y) => x - y);
const fmt = (a, unit = '') =>
  `p50 ${q(a, 0.5)?.toFixed(1)}${unit}  p90 ${q(a, 0.9)?.toFixed(1)}${unit}  p99 ${q(a, 0.99)?.toFixed(1)}${unit}  max ${a.at(-1)?.toFixed(1)}${unit}`;

const ok = polls.filter((p) => p.status === 200 && Array.isArray(p.buses));
const failed = polls.length - ok.length;
const pollGaps = [];
for (let i = 1; i < ok.length; i++) pollGaps.push((Date.parse(ok[i].t) - Date.parse(ok[i - 1].t)) / 1000);

// Per vehicle: its samples in order, one per poll in which it appeared.
const tracks = new Map();
const ages = [];
for (const [i, p] of ok.entries()) {
  const at = Date.parse(p.t);
  for (const b of p.buses) {
    const ts = parseTs(b.timestamp);
    ages.push((at - ts) / 1000);
    const key = `${b.company}:${b.busId}`;
    const list = tracks.get(key) ?? [];
    list.push({ i, at, ts, c: b.location.coordinates, speed: b.speed, line: b.line, variant: b.lineVariantId });
    tracks.set(key, list);
  }
}

const absences = []; // seconds a vehicle was missing before coming back
const jumps = []; // implied km/h between two distinct reports
const impossible = [];
let repeats = 0;
let fresh = 0;
let backwards = 0;
let lineChanges = 0;
let variantChanges = 0;
const speedPairs = []; // [reported km/h, measured km/h]
for (const [id, list] of tracks) {
  for (let k = 1; k < list.length; k++) {
    const a = list[k - 1];
    const b = list[k];
    if (b.i - a.i > 1) absences.push((b.at - a.at) / 1000);
    if (b.line !== a.line) lineChanges++;
    if (b.variant !== a.variant) variantChanges++;
    if (b.ts === a.ts) {
      repeats++;
      continue;
    }
    if (b.ts < a.ts) {
      backwards++;
      continue;
    }
    fresh++;
    const dt = (b.ts - a.ts) / 1000;
    const kmh = (meters(a.c, b.c) / dt) * 3.6;
    jumps.push(kmh);
    if (kmh > 90 && meters(a.c, b.c) > 200) impossible.push({ id, line: b.line, kmh, m: meters(a.c, b.c), dt });
    if (dt <= 30 && b.speed != null) speedPairs.push([b.speed, kmh]);
  }
}

const span = ok.length ? (Date.parse(ok.at(-1).t) - Date.parse(ok[0].t)) / 3600_000 : 0;
console.log(`Recordings in ${dir}: ${files.length} files, ${span.toFixed(2)} h`);
console.log(`Polls: ${polls.length} (${failed} failed). Interval between good polls: ${fmt(sorted(pollGaps), 's')}`);
console.log(`Vehicles: ${tracks.size}. Positions: ${ages.length}`);
console.log(`\nAge of each position when it arrives: ${fmt(sorted(ages), 's')}`);
for (const lim of [30, 60, 120, 300]) {
  console.log(`  older than ${lim}s: ${((ages.filter((a) => a > lim).length / ages.length) * 100).toFixed(1)}%`);
}
console.log(
  `\nBetween two polls a vehicle: sends a new position ${fresh}, repeats the old one ${repeats}` +
    ` (${((repeats / (repeats + fresh)) * 100).toFixed(1)}%), goes back in time ${backwards}.`,
);
console.log(`Vehicles that vanish and come back: ${absences.length} absences. Duration: ${fmt(sorted(absences), 's')}`);
console.log(`Line changes on the same vehicle: ${lineChanges}. Variant changes: ${variantChanges}.`);
console.log(`\nSpeed implied by consecutive positions: ${fmt(sorted(jumps), ' km/h')}`);
console.log(`Impossible jumps (>90 km/h and >200 m): ${impossible.length}`);
for (const j of impossible.sort((a, b) => b.kmh - a.kmh).slice(0, 5)) {
  console.log(`  bus ${j.id} line ${j.line}: ${j.m.toFixed(0)} m in ${j.dt.toFixed(0)} s (${j.kmh.toFixed(0)} km/h)`);
}
if (speedPairs.length) {
  const diffs = sorted(speedPairs.map(([r, m]) => Math.abs(r - m)));
  const stoppedButMoving = speedPairs.filter(([r, m]) => r === 0 && m > 15).length;
  console.log(`Reported speed vs measured (|diff|, km/h): ${fmt(diffs)}`);
  console.log(`  reports 0 but moved over 15 km/h: ${stoppedButMoving} of ${speedPairs.length}`);
}

if (arrivalPolls.length) {
  const good = arrivalPolls.filter((p) => p.status === 200 && Array.isArray(p.arrivals));
  const rows = good.flatMap((p) => p.arrivals);
  const live = rows.filter((r) => r.real === true);
  const withBus = live.filter((r) => r.idBus != null);
  const withPos = live.filter((r) => Array.isArray(r.coordinates));
  console.log(
    `\nArrivals: ${arrivalPolls.length} polls at ${new Set(arrivalPolls.map((p) => p.stop)).size} stops` +
      ` (${arrivalPolls.length - good.length} failed), ${rows.length} rows.`,
  );
  console.log(
    `  live (real=true): ${live.length} (${((live.length / Math.max(1, rows.length)) * 100).toFixed(1)}%),` +
      ` with idBus ${withBus.length}, with position ${withPos.length}.`,
  );
  // Does the arrival's bus show up in the positions feed at the same time?
  const byBus = new Map();
  for (const p of ok) for (const b of p.buses) {
      // busId repeats across companies; within one line it does not.
      const k = `${b.line}:${b.busId}`;
      (byBus.get(k) ?? byBus.set(k, []).get(k)).push(Date.parse(p.t));
    }
  let matched = 0;
  for (const p of good) {
    const at = Date.parse(p.t);
    for (const r of p.arrivals) {
      if (r.real !== true || r.idBus == null) continue;
      if ((byBus.get(`${String(r.linea).trim()}:${r.idBus}`) ?? []).some((t) => Math.abs(t - at) < 30_000)) matched++;
    }
  }
  if (withBus.length) console.log(`  live arrivals whose bus is in the positions feed: ${matched} of ${withBus.length}`);
}
