// The only piece that talks to the Intendencia's API (one Durable Object for
// the whole app). It keeps the token, the last bus positions and a budget of
// calls, so the load on the Intendencia stays the same with 1 or 100.000
// users: at most 9 calls per minute, and none while nobody uses the app.

import { DurableObject } from 'cloudflare:workers';
import { CallBudget, arrivalsAt, compactBus } from './logic.js';
import stops from './stops.json';

const TOKEN_URL =
  'https://mvdapi-auth.montevideo.gub.uy/auth/realms/pci/protocol/openid-connect/token';
const API = 'https://api.montevideo.gub.uy/api/transportepublico';

/** The Intendencia caches `/buses` 10 s: asking more often brings nothing new. */
const FLEET_TTL = 10_000;
/** Lines someone asked for in this time are kept in the snapshot. */
const ACTIVE_FOR = 3 * 60_000;
/** More lines than this: the whole fleet in one call (~860 KB). */
const MAX_FILTERED_LINES = 30;
/** Route distances from `upcomingbuses`, per stop. */
const UPCOMING_TTL = 60_000;
/** Calls kept for the fleet when spending on `upcomingbuses`. */
const FLEET_RESERVE = 3;

export class Imm extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.budget = new CallBudget();
    this.token = null; // { value, until }
    this.fleet = { at: 0, all: false, lines: new Set(), buses: [] };
    this.fleetPending = null;
    this.activeLines = new Map(); // line -> last asked (ms)
    this.upcoming = new Map(); // stop -> { at, route: Map<bus, meters> }
    this.stats = { calls: 0, refused: 0, errors: 0 };
  }

  async fetch(request) {
    const url = new URL(request.url);
    const now = Date.now();
    try {
      switch (url.pathname) {
        case '/buses':
          return this.#buses(url, now);
        case '/arrivals':
          return this.#arrivals(url, now);
        case '/stats':
          return Response.json({
            ...this.stats,
            callsLastMinute: this.budget.limit - this.budget.left(now),
            fleetAgeS: this.fleet.at ? Math.round((now - this.fleet.at) / 1000) : null,
            fleetBuses: this.fleet.buses.length,
            activeLines: this.activeLines.size,
          });
      }
    } catch (e) {
      this.stats.errors++;
      return Response.json({ error: 'imm', detail: String(e?.message ?? e) }, { status: 502 });
    }
    return new Response('not found', { status: 404 });
  }

  // GET /buses?lines=60,141 (lines already parsed by the Worker)
  async #buses(url, now) {
    const lines = (url.searchParams.get('lines') ?? '').split(',').filter(Boolean);
    if (!lines.length) return Response.json({ error: 'lines' }, { status: 400 });
    await this.#ensureFleet(lines, now);
    const wanted = new Set(lines);
    return this.#reply({
      at: Math.round(this.fleet.at / 1000),
      buses: this.fleet.buses.filter((b) => wanted.has(b.line)),
    }, now);
  }

  // GET /arrivals?stop=2971
  async #arrivals(url, now) {
    const id = url.searchParams.get('stop') ?? '';
    const stop = stops[id];
    if (!stop) return Response.json({ error: 'stop' }, { status: 404 });
    const [lat, lng, lines] = stop;
    if (!lines.length) return this.#reply({ at: Math.round(now / 1000), arrivals: [] }, now);
    await this.#ensureFleet(lines, now);
    await this.#maybeUpcoming(id, lines, now);
    const up = this.upcoming.get(id);
    return this.#reply({
      at: Math.round(this.fleet.at / 1000),
      arrivals: arrivalsAt({
        lat,
        lng,
        lines,
        buses: this.fleet.buses,
        nowS: now / 1000,
        routeMeters: up && now - up.at < UPCOMING_TTL * 2 ? up.route : undefined,
      }),
    }, now);
  }

  #reply(body, now) {
    const stale = !this.fleet.at || now - this.fleet.at > FLEET_TTL * 3;
    return Response.json({ ...body, stale }, {
      headers: { 'Cache-Control': 'public, max-age=5' },
    });
  }

  // --- Fleet -----------------------------------------------------------------

  #covers(lines) {
    return this.fleet.all || lines.every((l) => this.fleet.lines.has(l));
  }

  async #ensureFleet(lines, now) {
    for (const l of lines) this.activeLines.set(l, now);
    for (const [l, t] of this.activeLines) if (now - t > ACTIVE_FOR) this.activeLines.delete(l);
    const fresh = now - this.fleet.at < FLEET_TTL;
    if (fresh && this.#covers(lines)) return;
    // Someone is already asking: wait for that answer instead of asking again.
    if (this.fleetPending) return this.fleetPending;
    if (!this.budget.take(now)) {
      this.stats.refused++;
      return; // the last snapshot is served (stale if too old)
    }
    this.fleetPending = this.#fetchFleet([...this.activeLines.keys()]).finally(() => {
      this.fleetPending = null;
    });
    return this.fleetPending;
  }

  async #fetchFleet(lines) {
    const all = lines.length > MAX_FILTERED_LINES;
    const q = all ? '' : `?lines=${encodeURIComponent(lines.join(','))}`;
    const res = await this.#get(`/buses${q}`);
    if (!res) return;
    const json = await res.json();
    const buses = [];
    for (const b of Array.isArray(json) ? json : []) {
      const c = compactBus(b);
      if (c) buses.push(c);
    }
    this.fleet = { at: Date.now(), all, lines: new Set(lines), buses };
  }

  // --- Route distances (`upcomingbuses`), only with spare calls --------------

  async #maybeUpcoming(stop, lines, now) {
    const up = this.upcoming.get(stop);
    if (up && now - up.at < UPCOMING_TTL) return;
    if (!this.budget.take(now, FLEET_RESERVE)) return;
    const res = await this.#get(
      `/buses/busstops/${encodeURIComponent(stop)}/upcomingbuses?lines=${encodeURIComponent(lines.join(','))}`,
    );
    if (!res) return;
    const json = await res.json();
    const route = new Map();
    for (const b of Array.isArray(json) ? json : []) {
      if (b?.busId != null && Number.isFinite(b.distance)) {
        route.set(String(b.busId).replace(/^bus:/, ''), b.distance);
      }
    }
    this.upcoming.set(stop, { at: Date.now(), route });
    if (this.upcoming.size > 500) this.upcoming.delete(this.upcoming.keys().next().value);
  }

  // --- HTTP to the Intendencia ------------------------------------------------

  /** GET [path] of the API (the call was already taken from the budget). */
  async #get(path, retry = true) {
    this.stats.calls++;
    const token = await this.#token();
    const res = await fetch(API + path, {
      headers: { Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(8000),
    });
    if ((res.status === 401 || res.status === 403) && retry) {
      this.token = null;
      return this.#get(path, false);
    }
    if (res.status === 429 || res.status >= 500) {
      this.budget.backOff(Date.now(), res.status === 429 ? 60_000 : 15_000);
      this.stats.errors++;
      return null;
    }
    if (!res.ok) {
      this.stats.errors++;
      return null;
    }
    return res;
  }

  async #token() {
    const now = Date.now();
    if (this.token && now < this.token.until) return this.token.value;
    const res = await fetch(TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'client_credentials',
        client_id: this.env.MVD_CLIENT_ID,
        client_secret: this.env.MVD_CLIENT_SECRET,
      }),
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) throw new Error(`token HTTP ${res.status}`);
    const json = await res.json();
    const ttl = Number(json.expires_in) || 300;
    // Renewed a minute early: the token lasts 5 minutes.
    this.token = { value: json.access_token, until: now + Math.max(30, ttl - 60) * 1000 };
    return this.token.value;
  }
}
