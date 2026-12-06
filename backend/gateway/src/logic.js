// Pure pieces of the gateway (tested with `node --test`): the call budget for
// the Intendencia's API, the compact bus format, arrival estimates and input
// checks. No I/O here.

/** The Intendencia allows 10 calls per minute per application. */
export const LIMIT_PER_MINUTE = 10;

/**
 * Calls made in the last minute, so we never go over the Intendencia's
 * limit. One call is kept as margin (the token, clocks that differ).
 */
export class CallBudget {
  constructor(limit = LIMIT_PER_MINUTE - 1, windowMs = 60_000) {
    this.limit = limit;
    this.windowMs = windowMs;
    this.calls = [];
    /** Until when the Intendencia asked us to wait (429 or failures). */
    this.blockedUntil = 0;
  }

  #prune(now) {
    while (this.calls.length && now - this.calls[0] >= this.windowMs) this.calls.shift();
  }

  /** Calls left now, keeping [reserve] for more important work. */
  left(now, reserve = 0) {
    if (now < this.blockedUntil) return 0;
    this.#prune(now);
    return Math.max(0, this.limit - reserve - this.calls.length);
  }

  /** Takes a call if there is one left; returns whether it did. */
  take(now, reserve = 0) {
    if (this.left(now, reserve) <= 0) return false;
    this.calls.push(now);
    return true;
  }

  /** The Intendencia said no (429) or failed: wait before asking again. */
  backOff(now, ms = 30_000) {
    this.blockedUntil = Math.max(this.blockedUntil, now + ms);
  }
}

/** A bus of `/buses` in the format we send to phones (short keys). */
export function compactBus(b) {
  const c = b?.location?.coordinates;
  if (!Array.isArray(c) || c.length !== 2) return null;
  const [lng, lat] = c;
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || (lat === 0 && lng === 0)) return null;
  const t = Date.parse(b.timestamp);
  return {
    // `/buses` says "bus:10:217", `upcomingbuses` "10:217": the same bus.
    id: String(b.busId).replace(/^bus:/, ''),
    line: String(b.line ?? '').trim(),
    variant: b.lineVariantId ?? null,
    dest: b.destination ?? null,
    lat: +lat.toFixed(6),
    lng: +lng.toFixed(6),
    t: Number.isFinite(t) ? Math.round(t / 1000) : null,
    speed: Number.isFinite(b.speed) ? b.speed : null,
  };
}

/** Meters between two points (haversine). */
export function meters(lat1, lng1, lat2, lng2) {
  const R = 6371000;
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

/** Average speed of a bus in Montevideo, stops included (~15 km/h). */
export const BUS_SPEED = 4.2;

/** Streets are not straight: route meters per straight-line meter. */
export const DETOUR = 1.35;

/** Farther than this, a bus is not "coming" to the stop yet. */
export const MAX_STRAIGHT = 9000;

/** A position older than this is not live anymore. */
export const MAX_AGE_S = 180;

/**
 * Buses of [lines] that may be coming to the stop at ([lat], [lng]), with an
 * estimate of minutes from the straight distance. [routeMeters] (bus id ->
 * meters along the route, from `upcomingbuses`) replaces the estimate when
 * the Intendencia gave it. Which of them really comes, and from which side,
 * is decided by the phone over the line's shape (BusTracker): here we only
 * keep the list short.
 */
export function arrivalsAt({ lat, lng, lines, buses, nowS, routeMeters = new Map(), perLine = 4 }) {
  const wanted = new Set(lines);
  const byLine = new Map();
  // The Intendencia sometimes lists one bus twice, with two variants of its
  // line and positions ~100 m apart (seen 2026-12-06: 50:955 on the 142, to
  // Punta Gorda and to Plaza España). The phone follows a bus by its id, so
  // only the record nearest the stop is kept.
  const nearest = new Map();
  for (const b of buses) {
    if (!wanted.has(b.line)) continue;
    const d = meters(lat, lng, b.lat, b.lng);
    const seen = nearest.get(b.id);
    if (!seen || d < seen.d) nearest.set(b.id, { b, d });
  }
  for (const { b } of nearest.values()) {
    if (!wanted.has(b.line)) continue;
    if (b.t != null && nowS - b.t > MAX_AGE_S) continue;
    const straight = meters(lat, lng, b.lat, b.lng);
    const route = routeMeters.get(b.id);
    if (route == null && straight > MAX_STRAIGHT) continue;
    const m = route ?? straight * DETOUR;
    const min = Math.max(0, Math.round(m / BUS_SPEED / 60));
    const list = byLine.get(b.line) ?? [];
    list.push({ bus: b.id, line: b.line, dest: b.dest, min, lat: b.lat, lng: b.lng, t: b.t });
    byLine.set(b.line, list);
  }
  const out = [];
  for (const list of byLine.values()) {
    list.sort((a, b) => a.min - b.min);
    out.push(...list.slice(0, perLine));
  }
  return out.sort((a, b) => a.min - b.min);
}

/** Comma-separated line list from a query, cleaned (max [max] lines). */
export function parseLines(raw, max = 40) {
  if (!raw) return [];
  const out = new Set();
  for (const s of String(raw).split(',')) {
    const l = s.trim();
    if (/^[A-Za-z0-9 ]{1,6}$/.test(l)) out.add(l);
    if (out.size >= max) break;
  }
  return [...out];
}

/** Montevideo and its surroundings: a point outside cannot be planned. */
export const AREA = { west: -56.6, south: -35.0, east: -55.8, north: -34.6 };

export function inArea(lat, lng) {
  return (
    Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    lat >= AREA.south &&
    lat <= AREA.north &&
    lng >= AREA.west &&
    lng <= AREA.east
  );
}

/**
 * Checks a trip-plan request from the app and returns OTP's variables, or an
 * error message. The query itself is fixed in the gateway: phones only send
 * where from, where to and when.
 */
export function planVariables(body) {
  const v = body?.variables ?? body;
  if (!v || typeof v !== 'object') return { error: 'body' };
  const { fromLat, fromLon, toLat, toLon, date, time } = v;
  if (!inArea(fromLat, fromLon)) return { error: 'from' };
  if (!inArea(toLat, toLon)) return { error: 'to' };
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date ?? '')) return { error: 'date' };
  if (!/^\d{2}:\d{2}(:\d{2})?$/.test(time ?? '')) return { error: 'time' };
  const n = Math.min(8, Math.max(1, Number.isInteger(v.n) ? v.n : 8));
  return { variables: { fromLat, fromLon, toLat, toLon, date, time, n } };
}
