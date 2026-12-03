/**
 * Overhead camera maths (DESIGN §1): pan and zoom only, never rotation, never a projection change.
 * Pure functions on a plain state, so they are unit-tested without Phaser.
 *
 * `x`,`y` is the world point at the centre of the view; screen = (world - centre) * zoom + view/2.
 */

export interface CameraState {
  x: number;
  y: number;
  zoom: number;
}

export interface Bounds {
  viewW: number;
  viewH: number;
  worldW: number;
  worldH: number;
  minZoom: number;
  maxZoom: number;
}

/** Tuning values (the user judges feel by playing). */
export const CAMERA = {
  /** Keyboard and edge pan speed in screen pixels per second (independent of zoom). */
  panSpeed: 900,
  /** Edge pan triggers within this many screen pixels of the canvas border. */
  edgeMargin: 12,
  /** Zoom factor per wheel notch. */
  zoomStep: 1.15,
  /** Closest zoom. */
  maxZoom: 2.5,
  /** Floor for the farthest zoom; the real floor also keeps the view inside the map. */
  minZoom: 0.4,
} as const;

/** Lowest allowed zoom: never show the dark void outside the map, never go below `CAMERA.minZoom`. */
export function minZoomFor(viewW: number, viewH: number, worldW: number, worldH: number): number {
  return Math.max(CAMERA.minZoom, viewW / worldW, viewH / worldH);
}

/** Clamps zoom, then the centre so the view stays inside the world. */
export function clampCamera(c: CameraState, b: Bounds): CameraState {
  const zoom = Math.min(b.maxZoom, Math.max(b.minZoom, c.zoom));
  const halfW = b.viewW / zoom / 2;
  const halfH = b.viewH / zoom / 2;
  const clampAxis = (v: number, half: number, world: number): number =>
    half * 2 >= world ? world / 2 : Math.min(world - half, Math.max(half, v));
  return { x: clampAxis(c.x, halfW, b.worldW), y: clampAxis(c.y, halfH, b.worldH), zoom };
}

/** Moves the view by a screen-pixel offset (drag or key pan), then clamps. */
export function panByScreen(c: CameraState, dxScreen: number, dyScreen: number, b: Bounds): CameraState {
  return clampCamera({ x: c.x + dxScreen / c.zoom, y: c.y + dyScreen / c.zoom, zoom: c.zoom }, b);
}

/** Multiplies the zoom while keeping the world point under the screen position (sx, sy) fixed. */
export function zoomAt(c: CameraState, factor: number, sx: number, sy: number, b: Bounds): CameraState {
  const zoom = Math.min(b.maxZoom, Math.max(b.minZoom, c.zoom * factor));
  const wx = c.x + (sx - b.viewW / 2) / c.zoom;
  const wy = c.y + (sy - b.viewH / 2) / c.zoom;
  return clampCamera({ x: wx - (sx - b.viewW / 2) / zoom, y: wy - (sy - b.viewH / 2) / zoom, zoom }, b);
}

export function screenToWorld(c: CameraState, sx: number, sy: number, b: Bounds): { x: number; y: number } {
  return { x: c.x + (sx - b.viewW / 2) / c.zoom, y: c.y + (sy - b.viewH / 2) / c.zoom };
}

export function worldToScreen(c: CameraState, wx: number, wy: number, b: Bounds): { x: number; y: number } {
  return { x: (wx - c.x) * c.zoom + b.viewW / 2, y: (wy - c.y) * c.zoom + b.viewH / 2 };
}

/** Pan direction (-1, 0 or 1 per axis) from the pointer being at the screen edge. */
export function edgeDirection(px: number, py: number, viewW: number, viewH: number, margin: number): { x: number; y: number } {
  return {
    x: px <= margin ? -1 : px >= viewW - margin ? 1 : 0,
    y: py <= margin ? -1 : py >= viewH - margin ? 1 : 0,
  };
}
