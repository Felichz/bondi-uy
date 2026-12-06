import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  CallBudget,
  arrivalsAt,
  compactBus,
  meters,
  parseLines,
  planVariables,
} from '../src/logic.js';

test('the budget never allows more than 9 calls in a minute', () => {
  const b = new CallBudget();
  let taken = 0;
  for (let s = 0; s < 60; s++) if (b.take(s * 1000)) taken++;
  assert.equal(taken, 9);
  // A minute after the first call, there is room again.
  assert.equal(b.take(60_000), true);
});

test('spare calls keep room for the fleet', () => {
  const b = new CallBudget();
  for (let i = 0; i < 6; i++) assert.equal(b.take(0, 3), true);
  assert.equal(b.take(0, 3), false); // only the reserve is left
  assert.equal(b.take(0), true); // the fleet can still use it
});

test('after a 429 nothing is asked until the wait ends', () => {
  const b = new CallBudget();
  b.backOff(0, 30_000);
  assert.equal(b.take(29_999), false);
  assert.equal(b.take(30_000), true);
});

test('compactBus keeps what phones need and the same id as upcomingbuses', () => {
  const c = compactBus({
    busId: 'bus:10:217',
    line: '468',
    lineVariantId: 9267,
    destination: 'PORTONES',
    timestamp: '2026-12-04T10:46:36-03:00',
    speed: 12,
    location: { type: 'Point', coordinates: [-56.1, -34.9] },
  });
  assert.deepEqual(c, {
    id: '10:217',
    line: '468',
    variant: 9267,
    dest: 'PORTONES',
    lat: -34.9,
    lng: -56.1,
    t: Date.parse('2026-12-04T13:46:36Z') / 1000,
    speed: 12,
  });
  assert.equal(compactBus({ busId: 'x', location: { coordinates: [0, 0] } }), null);
  assert.equal(compactBus({ busId: 'x' }), null);
});

test('arrivals keep the lines of the stop, near and live buses, nearest first', () => {
  const stop = { lat: -34.9, lng: -56.16 };
  const nowS = 1_000_000;
  const bus = (id, line, dLat, age = 10) => ({
    id, line, dest: 'X', lat: stop.lat + dLat, lng: stop.lng, t: nowS - age,
  });
  const out = arrivalsAt({
    ...stop,
    lines: ['60', '141'],
    nowS,
    buses: [
      bus('a', '60', 0.02), // ~2.2 km
      bus('b', '60', 0.005), // ~560 m
      bus('c', '141', 0.2), // ~22 km: too far
      bus('d', '999', 0.001), // another line
      bus('e', '141', 0.01, 600), // 10 minutes old: not live
    ],
  });
  assert.deepEqual(out.map((a) => a.bus), ['b', 'a']);
  assert.ok(out[0].min < out[1].min);
});

test('a bus the Intendencia lists twice arrives once, the nearest record', () => {
  const nowS = 1_000_000;
  const out = arrivalsAt({
    lat: -34.9,
    lng: -56.16,
    lines: ['142'],
    nowS,
    buses: [
      { id: '50:955', line: '142', dest: 'PUNTA GORDA', lat: -34.905, lng: -56.16, t: nowS },
      { id: '50:955', line: '142', dest: 'PLAZA ESPAÑA', lat: -34.904, lng: -56.16, t: nowS },
    ],
  });
  assert.equal(out.length, 1);
  assert.equal(out[0].dest, 'PLAZA ESPAÑA');
});

test('a route distance from the Intendencia replaces the estimate', () => {
  const nowS = 1_000_000;
  const out = arrivalsAt({
    lat: -34.9,
    lng: -56.16,
    lines: ['60'],
    nowS,
    buses: [{ id: 'a', line: '60', lat: -34.9, lng: -56.16, t: nowS }],
    routeMeters: new Map([['a', 4200 * 6]]),
  });
  assert.equal(out[0].min, 100);
});

test('meters is about right', () => {
  const m = meters(-34.9, -56.16, -34.91, -56.16);
  assert.ok(Math.abs(m - 1112) < 5, `${m}`);
});

test('parseLines cleans and caps the list', () => {
  assert.deepEqual(parseLines('60, 141,,<script>,D10'), ['60', '141', 'D10']);
  assert.equal(parseLines(Array.from({ length: 50 }, (_, i) => i).join(',')).length, 40);
  assert.deepEqual(parseLines(null), []);
});

test('planVariables accepts the app variables and refuses points outside Montevideo', () => {
  const ok = { fromLat: -34.9, fromLon: -56.1, toLat: -34.91, toLon: -56.2, date: '2026-12-04', time: '14:00:00', n: 8 };
  assert.deepEqual(planVariables({ variables: ok }).variables, ok);
  assert.equal(planVariables({ variables: { ...ok, n: 50 } }).variables.n, 8);
  // The emulator's default location (Mountain View) and NaN never reach OTP.
  assert.equal(planVariables({ variables: { ...ok, fromLat: 37.42, fromLon: -122.08 } }).error, 'from');
  assert.equal(planVariables({ variables: { ...ok, toLat: NaN } }).error, 'to');
  assert.equal(planVariables({ variables: { ...ok, date: 'tomorrow' } }).error, 'date');
  assert.equal(planVariables(null).error, 'body');
});
