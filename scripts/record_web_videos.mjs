// Records the video trips (lib/main_video.dart) played in Chrome, one video
// each, into videos/ (kept out of git). Smoother than the emulator: the
// browser draws with the real GPU.
//
//   flutter build web -t lib/main_video.dart -o build/web_video
//   node scripts/record_web_videos.mjs [trips: 1 2 3 4 5] [--speed 15]
//
// Needs the local OTP on port 8080. Chrome is opened off screen (so it does
// not get in the way) with its throttling of hidden windows turned off; the
// frames come from DevTools' screencast, at the size of a phone (412x892, 2x),
// and are joined with ffmpeg at their real times. The app prints "VIDEO
// ready" / "VIDEO end" on the console, and the video is cut there.

import { spawn, execFileSync } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync, existsSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, extname, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const site = join(root, 'build', 'web_video');
const chrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const names = ['malvin-plaza', 'malvin-ingenieria', 'colon-clinicas', 'cerro-trescruces', 'pocitos-ingenieria-en'];

const args = process.argv.slice(2);
let speed = 15;
const trips = [];
for (let i = 0; i < args.length; i++) {
  if (args[i] === '--speed') speed = Number(args[++i]);
  else trips.push(Number(args[i]));
}
if (!trips.length) trips.push(1, 2, 3, 4, 5);
if (!existsSync(join(site, 'index.html'))) {
  console.error('Build first: flutter build web -t lib/main_video.dart -o build/web_video');
  process.exit(1);
}
mkdirSync(join(root, 'videos'), { recursive: true });

// Static server for the build.
const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json',
  '.wasm': 'application/wasm', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf',
  '.css': 'text/css', '.bin': 'application/octet-stream', '.frag': 'application/octet-stream',
};
const server = createServer((req, res) => {
  let path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (path.endsWith('/')) path += 'index.html';
  const file = join(site, path);
  if (!file.startsWith(site) || !existsSync(file)) {
    res.writeHead(404).end();
    return;
  }
  res.writeHead(200, { 'Content-Type': types[extname(file)] ?? 'application/octet-stream' });
  res.end(readFileSync(file));
});
await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
const port = server.address().port;

const sleep = (ms) => new Promise((ok) => setTimeout(ok, ms));

/** A minimal DevTools connection. */
async function connect(url) {
  const ws = new WebSocket(url);
  await new Promise((ok, fail) => {
    ws.onopen = ok;
    ws.onerror = fail;
  });
  let id = 0;
  const waiting = new Map();
  const handlers = new Map();
  ws.onmessage = (m) => {
    const msg = JSON.parse(m.data);
    if (msg.id && waiting.has(msg.id)) {
      const { ok, fail } = waiting.get(msg.id);
      waiting.delete(msg.id);
      msg.error ? fail(new Error(msg.error.message)) : ok(msg.result);
    } else if (msg.method) {
      handlers.get(msg.method)?.(msg.params);
    }
  };
  return {
    send: (method, params = {}) =>
      new Promise((ok, fail) => {
        waiting.set(++id, { ok, fail });
        ws.send(JSON.stringify({ id, method, params }));
      }),
    on: (method, fn) => handlers.set(method, fn),
    close: () => ws.close(),
  };
}

async function record(n) {
  const tmp = mkdtempSync(join(tmpdir(), 'bondi-web-video-'));
  const frames = join(tmp, 'frames');
  mkdirSync(frames);
  const debugPort = 9300 + n;
  const browser = spawn(chrome, [
    `--remote-debugging-port=${debugPort}`,
    `--user-data-dir=${join(tmp, 'profile')}`,
    '--no-first-run',
    '--no-default-browser-check',
    '--window-position=-2400,0',
    '--window-size=500,1000',
    '--disable-backgrounding-occluded-windows',
    '--disable-renderer-backgrounding',
    '--disable-background-timer-throttling',
    '--disable-features=CalculateNativeWinOcclusion',
    '--autoplay-policy=no-user-gesture-required',
    'about:blank',
  ]);
  try {
    let page;
    for (let i = 0; i < 50 && !page; i++) {
      await sleep(200);
      try {
        const list = await (await fetch(`http://127.0.0.1:${debugPort}/json/list`)).json();
        page = list.find((t) => t.type === 'page');
      } catch {}
    }
    if (!page) throw new Error('Chrome did not start');
    const cdp = await connect(page.webSocketDebuggerUrl);
    await cdp.send('Page.enable');
    await cdp.send('Runtime.enable');
    await cdp.send('Emulation.setDeviceMetricsOverride', {
      width: 412,
      height: 892,
      deviceScaleFactor: 2,
      mobile: false,
    });
    const marks = {};
    let failed = null;
    cdp.on('Runtime.consoleAPICalled', (p) => {
      const text = p.args.map((a) => a.value ?? '').join(' ');
      if (!text.startsWith('VIDEO')) return;
      const t = Date.now() / 1000;
      if (text.startsWith('VIDEO ready')) marks.ready = t;
      else if (text.startsWith('VIDEO end')) marks.end = t;
      else if (text.startsWith('VIDEO failed')) failed = text;
      console.log(`   ${text}`);
    });
    cdp.on('Runtime.exceptionThrown', (p) => {
      console.log(`   exception: ${p.exceptionDetails?.exception?.description?.split('\n')[0]}`);
    });
    const shots = [];
    cdp.on('Page.screencastFrame', (p) => {
      const file = join(frames, `${String(shots.length).padStart(6, '0')}.jpg`);
      writeFileSync(file, Buffer.from(p.data, 'base64'));
      shots.push({ file, t: p.metadata.timestamp });
      cdp.send('Page.screencastFrameAck', { sessionId: p.sessionId }).catch(() => {});
    });
    await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 88, everyNthFrame: 1 });
    await cdp.send('Page.navigate', {
      url: `http://127.0.0.1:${port}/?marco=0&viaje=${n}&speed=${speed}`,
    });
    const limit = Date.now() + 20 * 60 * 1000;
    while (!marks.end && !failed && Date.now() < limit) await sleep(500);
    await cdp.send('Page.stopScreencast').catch(() => {});
    cdp.close();
    if (!marks.end) throw new Error(failed ?? 'the trip did not end in time');

    // Each frame lasts until the next one; from half a second before the app
    // is ready to the end.
    const from = marks.ready - 0.5;
    const kept = shots.filter((s, i) => (shots[i + 1]?.t ?? Infinity) > from && s.t <= marks.end);
    let list = '';
    for (let i = 0; i < kept.length; i++) {
      const start = Math.max(kept[i].t, from);
      const stop = Math.min(kept[i + 1]?.t ?? marks.end, marks.end);
      list += `file '${kept[i].file.replaceAll('\\', '/')}'\nduration ${Math.max(stop - start, 0.001).toFixed(4)}\n`;
    }
    list += `file '${kept.at(-1).file.replaceAll('\\', '/')}'\n`;
    writeFileSync(join(tmp, 'list.txt'), list);
    const out = join(root, 'videos', `web-${n}-${names[n - 1]}.mp4`);
    execFileSync('ffmpeg', [
      '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', join(tmp, 'list.txt'),
      '-vf', 'fps=30,scale=720:-2', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '22',
      '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out,
    ]);
    const secs = marks.end - from;
    console.log(`   ok, video ${out} (${Math.round(secs)} s, ${kept.length} frames, ${(kept.length / secs).toFixed(1)} fps)`);
    return true;
  } finally {
    browser.kill();
    await sleep(1000);
    try {
      rmSync(tmp, { recursive: true, force: true });
    } catch {}
  }
}

let failedTrips = 0;
for (const n of trips) {
  console.log(`== trip ${n} (${names[n - 1]})`);
  try {
    await record(n);
  } catch (e) {
    failedTrips++;
    console.log(`   failed: ${e.message}`);
  }
}
server.close();
console.log(`${failedTrips} trips failed`);
process.exit(failedTrips ? 1 : 0);
