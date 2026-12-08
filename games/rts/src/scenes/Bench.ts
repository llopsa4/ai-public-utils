import Phaser from 'phaser';
import { TICK_MS } from '../config';
import figuresJson from '../data/figures.json';
import map01 from '../data/map01.json';
import { CAMERA, type Bounds, type CameraState, clampCamera, minZoomFor, panByScreen, zoomAt } from '../render/camera';
import { type FigureData, type PoseInput, FigState, Lod, loadFigures } from '../render/figure';
import { drawHorde } from '../render/hordeDraw';
import { FigureRenderer } from '../render/figures';
import { buildingSprite } from '../render/buildingSprite';
import { bakeTerrain } from '../render/terrain';
import { type BenchSetup, type VariantSpeed, makeBench, setBenchCount, stepBench } from '../sim/benchSetup';
import { Grid } from '../sim/grid';
import { Horde } from '../sim/horde';
import { Rng } from '../sim/rng';

/** Zombie counts the bench measures (DESIGN §9). */
export const BENCH_COUNTS = [100, 500, 1000, 2500] as const;
/** Seconds of settling before measuring each count, then seconds measured. */
const WARMUP_S = 2;
const MEASURE_S = 5;
const WALL_FILL = 0x5b5d5a;
const WALL_RIM = 0x3b3c3a;
const HQ_FILL = 0x8d8f8b;

export interface BenchResult {
  count: number;
  fps: number;
  /** Mean and worst frame time, ms. */
  frameMs: number;
  worstMs: number;
  /** Mean sim and figure-drawing CPU time per frame, ms. */
  simMs: number;
  drawMs: number;
  zoom: number;
}

interface Meter {
  frames: number;
  time: number;
  worst: number;
  sim: number;
  draw: number;
}

/**
 * `?bench` (DESIGN §9, PLAN R4): the horde on map01 walking to the Headquarters inside a wall
 * ring. On load it measures 100, 500, 1,000 and 2,500 zombies in turn and shows the table; then it
 * stays at 500. Keys 1–4 pick a count, R runs the series again, WASD and the wheel move the camera.
 */
export class Bench extends Phaser.Scene {
  results: BenchResult[] = [];
  /** Index into BENCH_COUNTS being measured, or -1 when the series is done or stopped. */
  running = -1;

  private setup!: BenchSetup;
  private horde!: Horde;
  private rng!: Rng;
  private speeds!: VariantSpeed[];
  private figData!: FigureData;
  private figures!: FigureRenderer;
  private bounds!: Bounds;
  private keys!: Record<'up' | 'down' | 'left' | 'right', Phaser.Input.Keyboard.Key>;
  private overlay!: HTMLDivElement;
  private acc = 0;
  private phaseTime = 0;
  private meter: Meter = { frames: 0, time: 0, worst: 0, sim: 0, draw: 0 };
  private lastSim = 0;
  private lastDraw = 0;
  private overlayTimer = 0;
  private readonly pin: PoseInput = { x: 0, y: 0, facing: 0, state: FigState.walk, phase: 0, t: 0, speed: 0, seed: 0 };

  constructor() {
    super('Bench');
  }

  create(): void {
    const grid = Grid.fromData(map01);
    bakeTerrain(this, grid);
    this.setup = makeBench(grid);
    this.drawWalls(grid);
    this.figData = loadFigures(figuresJson);
    this.speeds = this.figData.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
    this.figures = new FigureRenderer(this, this.figData, grid);
    this.rng = new Rng(1);
    this.horde = new Horde(this.setup.world, BENCH_COUNTS[BENCH_COUNTS.length - 1]);

    const { width: viewW, height: viewH } = this.scale;
    this.bounds = {
      viewW,
      viewH,
      worldW: grid.worldWidth,
      worldH: grid.worldHeight,
      minZoom: minZoomFor(viewW, viewH, grid.worldWidth, grid.worldHeight),
      maxZoom: CAMERA.maxZoom,
    };
    const hq = this.setup.hq;
    this.applyCamera(clampCamera({ x: (hq.cx + hq.size / 2) * grid.cell, y: (hq.cy + hq.size / 2) * grid.cell, zoom: 1 }, this.bounds));

    const kb = this.input.keyboard!;
    this.keys = {
      up: kb.addKey(Phaser.Input.Keyboard.KeyCodes.W),
      down: kb.addKey(Phaser.Input.Keyboard.KeyCodes.S),
      left: kb.addKey(Phaser.Input.Keyboard.KeyCodes.A),
      right: kb.addKey(Phaser.Input.Keyboard.KeyCodes.D),
    };
    (['ONE', 'TWO', 'THREE', 'FOUR'] as const).forEach((name, i) => {
      kb.addKey(Phaser.Input.Keyboard.KeyCodes[name]).on('down', () => {
        this.running = -1;
        this.setCount(BENCH_COUNTS[i]);
      });
    });
    kb.addKey(Phaser.Input.Keyboard.KeyCodes.R).on('down', () => this.startSeries());
    this.input.on('wheel', (p: Phaser.Input.Pointer, _o: unknown, _dx: number, dy: number) => {
      this.applyCamera(zoomAt(this.camState(), dy < 0 ? CAMERA.zoomStep : 1 / CAMERA.zoomStep, p.x, p.y, this.bounds));
    });

    this.overlay = document.createElement('div');
    this.overlay.id = 'bench';
    Object.assign(this.overlay.style, {
      position: 'fixed', left: '8px', top: '8px', padding: '8px 10px', background: 'rgba(0,0,0,0.7)',
      color: '#d8d8d8', font: '12px/1.4 monospace', whiteSpace: 'pre', pointerEvents: 'none', zIndex: '10',
    });
    document.body.appendChild(this.overlay);
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      this.overlay.remove();
      this.figures.destroy();
    });

    if (window.lp) {
      window.lp.bench = {
        scene: this,
        setCount: (n: number) => {
          this.running = -1;
          this.setCount(n);
        },
      };
    }
    this.startSeries();
  }

  /** Starts measuring every count in BENCH_COUNTS from the first. */
  startSeries(): void {
    this.results = [];
    this.running = 0;
    this.setCount(BENCH_COUNTS[0]);
  }

  /** Zombies now in the scene. */
  get count(): number {
    return this.horde.count;
  }

  update(_time: number, delta: number): void {
    const dt = Math.min(delta, 250);
    const t0 = performance.now();
    this.acc += dt;
    let steps = 0;
    while (this.acc >= TICK_MS && steps < 5) {
      stepBench(this.horde, this.setup, this.rng, TICK_MS / 1000);
      this.acc -= TICK_MS;
      steps++;
    }
    if (steps === 5) this.acc = 0; // too far behind: drop time rather than spiral
    const t1 = performance.now();
    this.drawHorde(dt / 1000, this.acc / TICK_MS);
    const t2 = performance.now();
    this.lastSim = t1 - t0;
    this.lastDraw = t2 - t1;
    this.measure(delta);
    this.moveCamera(delta);
    this.overlayTimer -= delta;
    if (this.overlayTimer <= 0) {
      this.overlayTimer = 250;
      this.showOverlay();
    }
  }

  private setCount(n: number): void {
    setBenchCount(this.horde, this.setup, this.speeds, this.rng, n);
    this.phaseTime = 0;
    this.meter = { frames: 0, time: 0, worst: 0, sim: 0, draw: 0 };
  }

  private measure(delta: number): void {
    if (this.running < 0) return;
    this.phaseTime += delta / 1000;
    if (this.phaseTime < WARMUP_S) return;
    const m = this.meter;
    m.frames++;
    m.time += delta;
    m.worst = Math.max(m.worst, delta);
    m.sim += this.lastSim;
    m.draw += this.lastDraw;
    if (this.phaseTime < WARMUP_S + MEASURE_S) return;
    this.results.push({
      count: BENCH_COUNTS[this.running],
      fps: (m.frames * 1000) / m.time,
      frameMs: m.time / m.frames,
      worstMs: m.worst,
      simMs: m.sim / m.frames,
      drawMs: m.draw / m.frames,
      zoom: this.cameras.main.zoom,
    });
    this.running++;
    if (this.running >= BENCH_COUNTS.length) {
      this.running = -1;
      this.setCount(500);
    } else this.setCount(BENCH_COUNTS[this.running]);
  }

  private drawHorde(frameDt: number, alpha: number): void {
    const f = this.figures;
    f.begin(this.cameras.main);
    drawHorde(f, this.figData, this.horde, this.pin, frameDt, alpha);
    f.end();
  }

  private showOverlay(): void {
    const fps = this.game.loop.actualFps;
    const d = this.figures.drawn;
    const lines = [
      'Last Perimeter bench   keys 1-4: 100/500/1000/2500   R: run series   WASD/wheel: camera',
      `zombies ${this.horde.count}   fps ${fps.toFixed(0)}   frame ${(1000 / fps).toFixed(1)} ms   sim ${this.lastSim.toFixed(2)} ms   draw ${this.lastDraw.toFixed(2)} ms`,
      `zoom ${this.cameras.main.zoom.toFixed(2)}   on screen: full ${d[Lod.full]}  mid ${d[Lod.mid]}  far ${d[Lod.far]}  off ${d[Lod.off]}`,
      this.running >= 0 ? `measuring ${BENCH_COUNTS[this.running]}…` : 'series done',
      '',
      ' count    fps  frame ms  worst ms  sim ms  draw ms  zoom',
      ...this.results.map(
        (r) =>
          `${String(r.count).padStart(6)} ${r.fps.toFixed(1).padStart(6)} ${r.frameMs.toFixed(2).padStart(9)} ${r.worstMs.toFixed(1).padStart(9)} ${r.simMs.toFixed(2).padStart(7)} ${r.drawMs.toFixed(2).padStart(8)} ${r.zoom.toFixed(2).padStart(5)}`,
      ),
    ];
    this.overlay.textContent = lines.join('\n');
  }

  private drawWalls(grid: Grid): void {
    const cell = grid.cell;
    const g = this.add.graphics().setDepth(5);
    const { width } = this.setup.world;
    const hq = this.setup.hq;
    for (const i of this.setup.walls) {
      const x = i % width;
      const y = (i - x) / width;
      if (x >= hq.cx && x < hq.cx + hq.size && y >= hq.cy && y < hq.cy + hq.size) continue;
      if (buildingSprite(this, grid, { id: 'wall', size: 1 }, x, y)) continue;
      g.fillStyle(WALL_RIM, 1).fillRect(x * cell, y * cell, cell, cell);
      g.fillStyle(WALL_FILL, 1).fillRect(x * cell + 3, y * cell + 3, cell - 6, cell - 6);
    }
    if (buildingSprite(this, grid, { id: 'headquarters', size: hq.size }, hq.cx, hq.cy)) return;
    const s = hq.size * cell;
    g.fillStyle(WALL_RIM, 1).fillRect(hq.cx * cell, hq.cy * cell, s, s);
    g.fillStyle(HQ_FILL, 1).fillRect(hq.cx * cell + 4, hq.cy * cell + 4, s - 8, s - 8);
  }

  private moveCamera(delta: number): void {
    const dx = (this.keys.right.isDown ? 1 : 0) - (this.keys.left.isDown ? 1 : 0);
    const dy = (this.keys.down.isDown ? 1 : 0) - (this.keys.up.isDown ? 1 : 0);
    if (dx === 0 && dy === 0) return;
    const step = (CAMERA.panSpeed * delta) / 1000;
    const len = Math.hypot(dx, dy);
    this.applyCamera(panByScreen(this.camState(), (dx / len) * step, (dy / len) * step, this.bounds));
  }

  private camState(): CameraState {
    const cam = this.cameras.main;
    return { x: cam.scrollX + cam.width / 2, y: cam.scrollY + cam.height / 2, zoom: cam.zoom };
  }

  private applyCamera(c: CameraState): void {
    const cam = this.cameras.main;
    cam.setZoom(c.zoom);
    cam.centerOn(c.x, c.y);
  }
}
