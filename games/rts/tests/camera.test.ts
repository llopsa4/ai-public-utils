import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  CAMERA,
  type Bounds,
  clampCamera,
  edgeDirection,
  minZoomFor,
  panByScreen,
  screenToWorld,
  worldToScreen,
  zoomAt,
} from '../src/render/camera';

const b: Bounds = { viewW: 1280, viewH: 720, worldW: 3072, worldH: 3072, minZoom: minZoomFor(1280, 720, 3072, 3072), maxZoom: CAMERA.maxZoom };

test('min zoom keeps the view inside the map and never drops below the floor', () => {
  assert.ok(b.minZoom >= 1280 / 3072);
  assert.ok(b.minZoom >= CAMERA.minZoom);
  assert.equal(minZoomFor(1280, 720, 100, 100), 12.8); // tiny map: must zoom in to cover
});

test('clamp keeps the whole view inside the world', () => {
  const c = clampCamera({ x: -500, y: 99999, zoom: 1 }, b);
  assert.equal(c.x, 640); // half the view width
  assert.equal(c.y, 3072 - 360);
});

test('clamp limits zoom to its range', () => {
  assert.equal(clampCamera({ x: 1500, y: 1500, zoom: 50 }, b).zoom, b.maxZoom);
  assert.equal(clampCamera({ x: 1500, y: 1500, zoom: 0.001 }, b).zoom, b.minZoom);
});

test('when the view is larger than the world the camera centres on it', () => {
  const small: Bounds = { ...b, worldW: 500, worldH: 400, minZoom: 0.1 };
  const c = clampCamera({ x: 10, y: 10, zoom: 1 }, small);
  assert.deepEqual([c.x, c.y], [250, 200]);
});

test('panning moves by screen pixels divided by zoom', () => {
  const c = panByScreen({ x: 1500, y: 1500, zoom: 2 }, 100, -50, b);
  assert.deepEqual([c.x, c.y], [1550, 1475]);
});

test('panning stops at the map edge', () => {
  const c = panByScreen({ x: 700, y: 400, zoom: 1 }, -5000, -5000, b);
  assert.deepEqual([c.x, c.y], [640, 360]);
});

test('zoom keeps the world point under the cursor fixed', () => {
  const before = { x: 1500, y: 1500, zoom: 1 };
  const sx = 900;
  const sy = 200;
  const anchor = screenToWorld(before, sx, sy, b);
  const after = zoomAt(before, 1.5, sx, sy, b);
  assert.equal(after.zoom, 1.5);
  const again = worldToScreen(after, anchor.x, anchor.y, b);
  assert.ok(Math.abs(again.x - sx) < 1e-9 && Math.abs(again.y - sy) < 1e-9);
});

test('zoom cannot pass its limits', () => {
  let c = { x: 1500, y: 1500, zoom: 1 };
  for (let i = 0; i < 40; i++) c = zoomAt(c, 1.5, 640, 360, b);
  assert.equal(c.zoom, b.maxZoom);
  for (let i = 0; i < 80; i++) c = zoomAt(c, 1 / 1.5, 640, 360, b);
  assert.equal(c.zoom, b.minZoom);
});

test('screen and world conversions are inverses', () => {
  const c = { x: 1234, y: 987, zoom: 1.7 };
  const w = screenToWorld(c, 321, 654, b);
  const s = worldToScreen(c, w.x, w.y, b);
  assert.ok(Math.abs(s.x - 321) < 1e-9 && Math.abs(s.y - 654) < 1e-9);
});

test('edge pan direction follows the pointer near the border', () => {
  assert.deepEqual(edgeDirection(0, 360, 1280, 720, 12), { x: -1, y: 0 });
  assert.deepEqual(edgeDirection(1279, 719, 1280, 720, 12), { x: 1, y: 1 });
  assert.deepEqual(edgeDirection(640, 5, 1280, 720, 12), { x: 0, y: -1 });
  assert.deepEqual(edgeDirection(640, 360, 1280, 720, 12), { x: 0, y: 0 });
});
