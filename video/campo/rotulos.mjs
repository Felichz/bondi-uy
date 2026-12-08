// The field clip's labels (video/campo), in the studio's style: the cards of Médano Labs' BondiUY clips
// (medano-kb, ops/clips-medano/bondiuy-inside/rotulos.mjs), drawn by Chrome in the studio's fonts and
// saved as transparent PNGs at 2x into video/assets/take/campo/rotulos/.
//
//   node video/campo/rotulos.mjs
//
// Needs Chrome and puppeteer-core (PUPPETEER_CORE, or the portfolio's checkout next to this repo).
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const SET = path.join(HERE, '../assets/take/campo');
const OUT = path.join(SET, 'rotulos');
fs.mkdirSync(OUT, { recursive: true });
const require = createRequire(import.meta.url);
const puppeteer = require(process.env.PUPPETEER_CORE ?? path.join(HERE, '../../../portfolio/node_modules/puppeteer-core'));
const CHROME = process.env.CHROME ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const FONTS = pathToFileURL(path.join(SET, 'fonts') + '/').href;

// Each card is one idea of the film, not a step of one trip, so they carry no numbers.
const steps = [
  'Pick where you’re going',
  'Planned on the phone in 39 ms',
  'It compares trips for you',
  'It takes you there, step by step',
  'Seven styles, light and dark',
  'Accessibility options',
];
// One word beside the phone for what the light is on, in the order the eye reads the options card.
const tips = ['Choices', 'Verdict', 'Trade-off'];
// The options in each style, this edition's seven then two of the dark ones (the film's light edition).
const styles = ['Essential', 'Sunset', 'Mist', 'Summer', 'Jacaranda', 'Rain', 'Ticket', 'Dusk', 'Night'];
const access = ['Larger text', 'Bold text', 'High contrast, 7:1'];

const css = `
@font-face{font-family:F;src:url(${FONTS}fraunces-latin-full-normal.woff2)}
@font-face{font-family:H;src:url(${FONTS}hanken-grotesk-latin-wght-normal.woff2);font-weight:100 900}
@font-face{font-family:M;src:url(${FONTS}ibm-plex-mono-latin-400-normal.woff2)}
html,body{margin:0;background:transparent}
.card{display:inline-flex;align-items:center;gap:14px;padding:13px 20px 13px 16px;background:#efe4cc;border-radius:12px;
  box-shadow:0 10px 30px rgba(30,20,10,.28),0 1px 0 rgba(255,255,255,.6) inset;color:#2a2018}
.n{font:500 15px/1 M;color:#b06a34;letter-spacing:.04em;border:1.5px solid #c98a52;border-radius:8px;padding:6px 7px 5px}
.t{font:500 27px/1.1 F;letter-spacing:-.005em}
.tag{display:inline-block;font:400 14px/1 M;color:#efe4cc;background:rgba(32,24,18,.72);padding:8px 11px;border-radius:7px;letter-spacing:.03em}
.sub{display:inline-block;font:500 17px/1 H;color:#efe4cc;background:rgba(32,24,18,.72);padding:9px 13px;border-radius:8px;letter-spacing:.005em}
.tip{display:inline-flex;align-items:center;gap:9px;padding:10px 16px 10px 13px;background:#efe4cc;border-radius:999px;
  box-shadow:0 8px 24px rgba(30,20,10,.3);font:600 19px/1 H;color:#2a2018;letter-spacing:-.005em}
.tip i{width:8px;height:8px;border-radius:50%;background:#c4532f}
.title{display:inline-block;padding:16px 22px;background:#efe4cc;border-radius:14px;box-shadow:0 10px 30px rgba(30,20,10,.28);color:#2a2018}
.title b{display:block;font:600 34px/1 H;letter-spacing:-.01em}
.title span{display:block;margin-top:6px;font:400 19px/1.2 H;color:#5a4a3a}
`;
const items = [
  ...steps.map((t, i) => [`paso-${i + 1}`, `<div class="card"><span class="t">${t}</span></div>`]),
  ...tips.map((t, i) => [`tip-${i}`, `<div class="tip"><i></i>${t}</div>`]),
  ...styles.map((t, i) => [`estilo-${i}`, `<span class="sub">${t}</span>`]),
  ...access.map((t, i) => [`a11y-${i}`, `<span class="sub">${t}</span>`]),
  ['tag', `<span class="tag">Recorded trip · sped up</span>`],
  ['titulo', `<div class="title"><b>BondiUY</b><span>A bus companion for Montevideo</span></div>`],
  ['cierre', `<div class="card"><span class="t">Try it: bondiuy.medanolabs.com</span></div>`],
];

const b = await puppeteer.launch({ executablePath: CHROME, headless: true });
const p = await b.newPage();
await p.setViewport({ width: 900, height: 200, deviceScaleFactor: 2 });
const page = path.join(OUT, 'x.html');
for (const [name, html] of items) {
  fs.writeFileSync(page, `<!doctype html><meta charset=utf-8><style>${css}</style><div id=w style="display:inline-block;padding:40px">${html}</div>`);
  await p.goto(pathToFileURL(page).href);
  await p.evaluate(() => document.fonts.ready);
  await (await p.$('#w')).screenshot({ path: path.join(OUT, name + '.png'), omitBackground: true });
}
fs.rmSync(page);
await b.close();
console.log('labels', items.length, '->', OUT);
