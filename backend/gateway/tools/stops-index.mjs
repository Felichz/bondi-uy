// Writes src/stops.json from the app's stop catalog (assets/data/stops.geojson):
// { "<stop id>": [lat, lng, ["<line>", ...]] }. The gateway uses it to know
// which lines pass by a stop and where it is, without asking the Intendencia.
//
//   node tools/stops-index.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const src = path.join(here, '../../../assets/data/stops.geojson');
const out = path.join(here, '../src/stops.json');

const g = JSON.parse(fs.readFileSync(src, 'utf8'));
const index = {};
for (const f of g.features) {
  const [lng, lat] = f.geometry.coordinates;
  const p = f.properties;
  index[p.stop_id] = [+lat.toFixed(6), +lng.toFixed(6), p.lines ?? []];
}
fs.writeFileSync(out, JSON.stringify(index));
console.log(`${Object.keys(index).length} stops -> ${out} (${fs.statSync(out).size} bytes)`);
