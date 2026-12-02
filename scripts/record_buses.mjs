// Records the live positions of Montevideo's buses from the Intendencia's
// transport API, to build test trips from real data (how buses really move,
// stop, bunch up, vanish from the feed or report stale positions).
//
//   node scripts/record_buses.mjs [--hours 2] [--every 15] [--out recordings]
//                                 [--stops 3177,1234] [--stops-every 30]
//
// --hours 0 records until stopped. --stops also records the arrivals the app
// itself reads (`siguientesParada/{stop}`) for those stops, into
// arrivals_<hour>.jsonl.gz, one line per stop and poll.
//
// Credentials, never in the repo: MVD_CLIENT_ID and MVD_CLIENT_SECRET from the
// environment, or from config/dev.json (kept out of git, same file the app
// builds with).
//
// Output: one gzipped JSON-lines file per hour in --out (kept out of git):
// each line is one poll, {t, ms, status, count, buses}, with the raw response,
// so nothing is lost to an early guess about which fields matter. A summary
// line is printed every few minutes.

import { readFileSync, mkdirSync, createWriteStream, existsSync } from 'node:fs';
import { join } from 'node:path';
import { createGzip } from 'node:zlib';

const TOKEN_URL =
  'https://mvdapi-auth.montevideo.gub.uy/auth/realms/pci/protocol/openid-connect/token';
const BUSES_URL = 'https://api.montevideo.gub.uy/api/transportepublico/buses';
const ARRIVALS_URL = 'https://api.montevideo.gub.uy/transporteRest/siguientesParada';

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i > 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback;
}

const hours = Number(arg('hours', '2'));
const everyS = Math.max(5, Number(arg('every', '15')));
const outDir = arg('out', 'recordings');
const stops = arg('stops', '').split(',').map((x) => x.trim()).filter(Boolean);
const stopsEveryS = Math.max(10, Number(arg('stops-every', '30')));

function credentials() {
  let id = process.env.MVD_CLIENT_ID;
  let secret = process.env.MVD_CLIENT_SECRET;
  if ((!id || !secret) && existsSync('config/dev.json')) {
    const c = JSON.parse(readFileSync('config/dev.json', 'utf8'));
    id ||= c.MVD_CLIENT_ID;
    secret ||= c.MVD_CLIENT_SECRET;
  }
  if (!id || !secret || id.startsWith('<') || secret.startsWith('<')) {
    console.error(
      'No credentials: set MVD_CLIENT_ID and MVD_CLIENT_SECRET, or fill config/dev.json (see config/dev.example.json).',
    );
    process.exit(2);
  }
  return { id, secret };
}

const { id, secret } = credentials();
let token = null;
let tokenUntil = 0;

async function getToken(force = false) {
  if (!force && token && Date.now() < tokenUntil) return token;
  const resp = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'client_credentials',
      client_id: id,
      client_secret: secret,
    }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!resp.ok) throw new Error(`token: HTTP ${resp.status}`);
  const json = await resp.json();
  token = json.access_token;
  tokenUntil = Date.now() + Math.max(30, (json.expires_in ?? 300) - 60) * 1000;
  return token;
}

async function poll(url = BUSES_URL) {
  const started = Date.now();
  let t = await getToken();
  let resp = await fetch(url, {
    headers: { Authorization: `Bearer ${t}` },
    signal: AbortSignal.timeout(20_000),
  });
  if (resp.status === 401 || resp.status === 403) {
    t = await getToken(true);
    resp = await fetch(url, {
      headers: { Authorization: `Bearer ${t}` },
      signal: AbortSignal.timeout(20_000),
    });
  }
  const text = await resp.text();
  let buses = null;
  try {
    buses = JSON.parse(text);
  } catch {
    buses = text.slice(0, 2000);
  }
  return {
    t: new Date(started).toISOString(),
    ms: Date.now() - started,
    status: resp.status,
    count: Array.isArray(buses) ? buses.length : null,
    buses,
  };
}

// One gzip file per hour and kind. Each line is flushed as written, so a
// killed process loses at most the poll in flight. A file is never reopened:
// appending after the cut end of a killed run would make what follows
// unreadable, so a restart within the same hour gets a new name.
mkdirSync(outDir, { recursive: true });
const open = new Map();
function writer(now, kind = 'buses') {
  const hour = now.toISOString().slice(0, 13).replace('T', '_');
  const current = open.get(kind);
  if (current?.hour === hour) return current.gz;
  current?.gz.end();
  const gz = createGzip();
  let path = join(outDir, `${kind}_${hour}.jsonl.gz`);
  for (let n = 2; existsSync(path); n++) path = join(outDir, `${kind}_${hour}_run${n}.jsonl.gz`);
  gz.pipe(createWriteStream(path, { flags: 'wx' }));
  open.set(kind, { hour, gz });
  return gz;
}
function put(kind, rec) {
  const gz = writer(new Date(rec.t), kind);
  gz.write(JSON.stringify(rec) + '\n');
  gz.flush();
}

const end = hours > 0 ? Date.now() + hours * 3600_000 : Infinity;
const stats = { polls: 0, ok: 0, errors: 0, lastCount: 0, lines: new Set(), vehicles: new Set() };
let lastSummary = 0;

function remember(buses) {
  if (!Array.isArray(buses)) return;
  for (const b of buses) {
    if (!b || typeof b !== 'object') continue;
    const line = b.line ?? b.linea ?? b.lineName ?? b.cod_linea;
    const vehicle = b.busId ?? b.id ?? b.codigoBus ?? b.vehicle ?? b.cod_bus;
    if (line != null) stats.lines.add(String(line));
    if (vehicle != null) stats.vehicles.add(String(vehicle));
  }
}

console.log(
  `Recording buses every ${everyS}s ` +
    (hours > 0 ? `for ${hours}h (until ${new Date(end).toLocaleTimeString()})` : 'until stopped') +
    ` into ${outDir}/` +
    (stops.length ? `, and arrivals at ${stops.length} stops every ${stopsEveryS}s.` : '.'),
);
let stopping = false;
process.on('SIGINT', () => (stopping = true));
process.on('SIGTERM', () => (stopping = true));

// Arrivals: one stop at a time, spread over the period, so requests don't burst.
const astats = { polls: 0, errors: 0, live: 0, rows: 0 };
async function arrivalsLoop() {
  let i = 0;
  const gap = (stopsEveryS * 1000) / stops.length;
  while (!stopping && Date.now() < end) {
    const tick = Date.now();
    const stop = stops[i++ % stops.length];
    astats.polls++;
    try {
      const rec = { stop, ...(await poll(`${ARRIVALS_URL}/${encodeURIComponent(stop)}`)) };
      if (rec.status !== 200) astats.errors++;
      if (Array.isArray(rec.buses)) {
        astats.rows += rec.buses.length;
        astats.live += rec.buses.filter((a) => a?.real === true).length;
      }
      rec.arrivals = rec.buses;
      delete rec.buses;
      put('arrivals', rec);
    } catch (e) {
      astats.errors++;
      put('arrivals', { t: new Date().toISOString(), stop, error: e.message });
    }
    const wait = gap - (Date.now() - tick);
    if (wait > 0) await new Promise((r) => setTimeout(r, wait));
  }
}
const arrivalsDone = stops.length ? arrivalsLoop() : Promise.resolve();

let delay = everyS * 1000;
while (!stopping && Date.now() < end) {
  const tick = Date.now();
  stats.polls++;
  try {
    const rec = await poll();
    put('buses', rec);
    if (rec.status === 200) {
      stats.ok++;
      stats.lastCount = rec.count ?? 0;
      remember(rec.buses);
      if (stats.ok === 1 && Array.isArray(rec.buses) && rec.buses[0]) {
        console.log('First bus, to see its fields:', JSON.stringify(rec.buses[0]));
      }
      delay = everyS * 1000;
    } else {
      stats.errors++;
      console.log(`${rec.t} HTTP ${rec.status}: ${String(rec.buses).slice(0, 200)}`);
      delay = Math.min(delay * 2, 5 * 60_000);
    }
  } catch (e) {
    stats.errors++;
    console.log(`${new Date().toISOString()} error: ${e.message}`);
    put('buses', { t: new Date().toISOString(), error: e.message });
    delay = Math.min(delay * 2, 5 * 60_000);
  }
  if (Date.now() - lastSummary > 5 * 60_000) {
    lastSummary = Date.now();
    console.log(
      `${new Date().toLocaleTimeString()}  polls ${stats.polls}  ok ${stats.ok}  errors ${stats.errors}  ` +
        `buses now ${stats.lastCount}  lines seen ${stats.lines.size}  vehicles seen ${stats.vehicles.size}` +
        (stops.length
          ? `  | arrivals polls ${astats.polls}  errors ${astats.errors}  live ${astats.live}/${astats.rows}`
          : ''),
    );
  }
  const wait = delay - (Date.now() - tick);
  if (wait > 0) await new Promise((r) => setTimeout(r, wait));
}
await arrivalsDone;
for (const { gz } of open.values()) gz.end();
console.log(
  `Done: ${stats.polls} polls, ${stats.ok} ok, ${stats.errors} errors, ${stats.lines.size} lines, ${stats.vehicles.size} vehicles.`,
);
