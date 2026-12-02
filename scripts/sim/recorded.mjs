// The recorded bus positions, cleaned for simulation:
// - a vehicle is company + busId (busId repeats across companies);
// - when a vehicle appears twice in a poll (the old trip lingers for up to
//   ten minutes after the bus turns around), only its newest report counts;
// - a report repeated in later polls is one sample, at the time the bus sent it;
// - positions at (0, 0) are dropped.

import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync, constants } from 'node:zlib';

export const meters = ([lng1, lat1], [lng2, lat2]) =>
  Math.hypot((lng1 - lng2) * 111320 * Math.cos((lat1 * Math.PI) / 180), (lat1 - lat2) * 110540);

const parseTs = (s) => Date.parse(s.replace(/([+-]\d\d)$/, '$1:00'));

export function readLines(file) {
  const text = gunzipSync(readFileSync(file), { finishFlush: constants.Z_SYNC_FLUSH }).toString();
  const out = [];
  for (const l of text.split('\n')) {
    if (!l.trim()) continue;
    try {
      out.push(JSON.parse(l));
    } catch {
      // The line cut by a killed recorder.
    }
  }
  return out;
}

/// Samples per variant: Map<variant, Map<vehicle, [{at, c, speed}]>>, sorted.
export function loadPositions(dir) {
  const polls = readdirSync(dir)
    .filter((f) => f.startsWith('buses_') && f.endsWith('.jsonl.gz'))
    .flatMap((f) => readLines(join(dir, f)))
    .filter((p) => p.status === 200 && Array.isArray(p.buses));
  const positions = new Map();
  const seen = new Set();
  let from = Infinity;
  let to = -Infinity;
  for (const p of polls) {
    const at = Date.parse(p.t);
    from = Math.min(from, at);
    to = Math.max(to, at);
    const newest = new Map();
    for (const b of p.buses) {
      const vehicle = `${b.company}:${b.busId}`;
      const prev = newest.get(vehicle);
      if (!prev || b.timestamp > prev.timestamp) newest.set(vehicle, b);
    }
    for (const [vehicle, b] of newest) {
      const c = b.location?.coordinates;
      if (!c || (c[0] === 0 && c[1] === 0)) continue;
      const ts = parseTs(b.timestamp);
      const key = `${vehicle}@${ts}`;
      if (seen.has(key)) continue;
      seen.add(key);
      const variant = String(b.lineVariantId);
      const byVehicle = positions.get(variant) ?? positions.set(variant, new Map()).get(variant);
      const list = byVehicle.get(vehicle) ?? byVehicle.set(vehicle, []).get(vehicle);
      list.push({ at: ts, c, speed: b.speed });
    }
  }
  for (const byVehicle of positions.values()) {
    for (const list of byVehicle.values()) list.sort((a, b) => a.at - b.at);
  }
  return { positions, from, to };
}

/// Times a bus of [variant] passed by [stop] ([lng, lat]): the closest sample
/// of each approach within [radius] meters. Sorted by time.
export function passesByStop(positions, variant, stop, radius = 120) {
  const out = [];
  for (const [vehicle, list] of positions.get(variant) ?? []) {
    let best = null;
    let lastNear = -Infinity;
    for (const s of list) {
      const d = meters(s.c, stop);
      if (d > radius) continue;
      if (best && s.at - lastNear > 5 * 60_000) {
        out.push(best);
        best = null;
      }
      if (!best || d < best.distance) best = { vehicle, at: s.at, distance: d };
      lastNear = s.at;
    }
    if (best) out.push(best);
  }
  return out.sort((a, b) => a.at - b.at);
}
