// BondiUY's backend, the only address the app talks to (docs/backend.md).
//
//   GET  /v1/arrivals?stop=2971     buses coming to a stop (Intendencia, via Imm)
//   GET  /v1/buses?lines=60,141     positions of the buses of some lines
//   POST /v1/plan                   trip plan (OTP on Cloud Run); body: OTP's variables
//   GET  /v1/places?q=...&lat&lon   address search (Photon), cached a day
//   GET  /v1/warm                   wakes OTP up while the user types
//   GET  /v1/health
//
// Secrets (wrangler secret put): MVD_CLIENT_ID, MVD_CLIENT_SECRET, GCP_SA_KEY.
// Vars: OTP_URL (Cloud Run base URL), PHOTON_URL.

import { idToken } from './gcp.js';
import { parseLines, planVariables } from './logic.js';

export { Imm } from './imm.js';

const OTP_GRAPHQL = '/otp/routers/default/index/graphql';

// The same query as the app's (lib/logic/services/otp.dart, queryPlanOtp):
// phones send only the variables, so nobody can send OTP expensive queries.
const PLAN_QUERY = `
query Plan($fromLat: Float!, $fromLon: Float!, $toLat: Float!, $toLon: Float!,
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
        route { gtfsId shortName longName }
        trip { gtfsId tripHeadsign shapeId }
        legGeometry { points }
        intermediateStops { gtfsId name lat lon }
      }
    }
  }
}`;

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

const json = (body, status = 200, headers = {}) =>
  Response.json(body, { status, headers: { ...CORS, ...headers } });

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') return new Response(null, { headers: CORS });
    const url = new URL(request.url);

    if (env.LIMITER && url.pathname !== '/v1/health') {
      const ip = request.headers.get('CF-Connecting-IP') ?? 'unknown';
      const { success } = await env.LIMITER.limit({ key: ip });
      if (!success) return json({ error: 'too many requests' }, 429, { 'Retry-After': '30' });
    }

    try {
      switch (`${request.method} ${url.pathname}`) {
        case 'GET /v1/health':
          return json({ ok: true });
        case 'GET /v1/arrivals':
          return cached(request, ctx, () => imm(env, `/arrivals?stop=${encodeURIComponent(url.searchParams.get('stop') ?? '')}`));
        case 'GET /v1/buses': {
          const lines = parseLines(url.searchParams.get('lines')).sort();
          if (!lines.length) return json({ error: 'lines' }, 400);
          return cached(request, ctx, () => imm(env, `/buses?lines=${encodeURIComponent(lines.join(','))}`));
        }
        case 'GET /v1/stats':
          return imm(env, '/stats');
        case 'POST /v1/plan':
          return plan(request, env);
        case 'GET /v1/warm':
          ctx.waitUntil(warm(env));
          return json({ ok: true }, 202);
        case 'GET /v1/places':
          return places(request, url, env, ctx);
      }
    } catch (e) {
      return json({ error: 'gateway', detail: String(e?.message ?? e) }, 502);
    }
    return json({ error: 'not found' }, 404);
  },

  // Cron (wrangler.jsonc): keeps OTP awake during the hours buses run.
  async scheduled(_event, env, ctx) {
    ctx.waitUntil(warm(env, true));
  },
};

/** One Durable Object for the whole app: one budget, one token, one snapshot. */
async function imm(env, path) {
  const stub = env.IMM.get(env.IMM.idFromName('imm'));
  const res = await stub.fetch(`https://imm${path}`);
  return new Response(res.body, { status: res.status, headers: { ...Object.fromEntries(res.headers), ...CORS } });
}

/** Serves from Cloudflare's cache when someone asked the same in the last seconds. */
async function cached(request, ctx, produce) {
  const cache = caches.default;
  const key = new Request(new URL(request.url).toString(), { method: 'GET' });
  const hit = await cache.match(key);
  if (hit) return hit;
  const res = await produce();
  if (res.ok) ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

async function otpHeaders(env) {
  const h = { 'Content-Type': 'application/json' };
  if (env.GCP_SA_KEY) h.Authorization = `Bearer ${await idToken(env.GCP_SA_KEY, env.OTP_URL)}`;
  return h;
}

async function plan(request, env) {
  if (!env.OTP_URL) return json({ error: 'otp not configured' }, 503);
  let body;
  try {
    body = await request.json();
  } catch {
    return json({ error: 'body' }, 400);
  }
  const { variables, error } = planVariables(body);
  if (error) return json({ error }, 400);
  let res;
  try {
    res = await fetch(env.OTP_URL + OTP_GRAPHQL, {
      method: 'POST',
      headers: await otpHeaders(env),
      body: JSON.stringify({ query: PLAN_QUERY, variables }),
      // Cloud Run may be starting OTP (~10-20 s): wait for it.
      signal: AbortSignal.timeout(40_000),
    });
  } catch (e) {
    return json({ error: 'otp unavailable', detail: String(e?.message ?? e) }, 503, { 'Retry-After': '5' });
  }
  return new Response(res.body, {
    status: res.status,
    headers: { ...CORS, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });
}

let lastWarm = 0;

/** Asks OTP something cheap so Cloud Run starts it (or keeps it) running. */
async function warm(env, force = false) {
  if (!env.OTP_URL) return;
  const now = Date.now();
  if (!force && now - lastWarm < 60_000) return;
  lastWarm = now;
  try {
    await fetch(env.OTP_URL + '/otp/actuators/health', {
      headers: await otpHeaders(env),
      signal: AbortSignal.timeout(40_000),
    });
  } catch {
    // Nobody waits for this answer.
  }
}

async function places(request, url, env, ctx) {
  const q = (url.searchParams.get('q') ?? '').trim().slice(0, 80);
  if (!q) return json({ type: 'FeatureCollection', features: [] });
  // Rounded bias: nearby people share the cached answer.
  const lat = Number(url.searchParams.get('lat'));
  const lon = Number(url.searchParams.get('lon'));
  const bias = Number.isFinite(lat) && Number.isFinite(lon) ? [lat.toFixed(2), lon.toFixed(2)] : ['-34.90', '-56.16'];
  const key = new Request(`https://places.cache/?q=${encodeURIComponent(q.toLowerCase())}&b=${bias.join(',')}`);
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return hit;
  const target = new URL(env.PHOTON_URL || 'https://photon.komoot.io/api/');
  target.search = new URLSearchParams({ q, lat: bias[0], lon: bias[1], limit: '6', bbox: '-56.45,-34.95,-55.95,-34.70' });
  const res = await fetch(target, { headers: { 'User-Agent': 'BondiUY/1.0 (transit app backend)' }, signal: AbortSignal.timeout(8000) });
  if (!res.ok) return json({ error: 'places', status: res.status }, 502);
  const out = new Response(res.body, {
    headers: { ...CORS, 'Content-Type': 'application/json', 'Cache-Control': 'public, max-age=86400' },
  });
  ctx.waitUntil(cache.put(key, out.clone()));
  return out;
}
