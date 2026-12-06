// BondiUY's backend, the only address the app talks to (docs/backend.md).
//
//   GET  /v1/arrivals?stop=2971     buses coming to a stop (Intendencia, via Imm)
//   GET  /v1/buses?lines=60,141     positions of the buses of some lines
//   GET  /v1/places?q=...&lat&lon   address search (Photon), cached a day
//   GET  /v1/health
//
// Secrets (wrangler secret put): MVD_CLIENT_ID, MVD_CLIENT_SECRET.
// Vars: PHOTON_URL.
// Trips are planned on the phone (docs/planner.md): the backend never plans.

import { parseLines } from './logic.js';

export { Imm } from './imm.js';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, OPTIONS',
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
        case 'GET /v1/places':
          return places(request, url, env, ctx);
      }
    } catch (e) {
      return json({ error: 'gateway', detail: String(e?.message ?? e) }, 502);
    }
    return json({ error: 'not found' }, 404);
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
