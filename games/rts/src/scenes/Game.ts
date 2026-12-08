import Phaser from 'phaser';
import buildingsJson from '../data/buildings.json';
import clockJson from '../data/clock.json';
import figuresJson from '../data/figures.json';
import map01 from '../data/map01.json';
import resourcesJson from '../data/resources.json';
import researchJson from '../data/research.json';
import unlocksJson from '../data/unlocks.json';
import wavesJson from '../data/waves.json';
import combatJson from '../data/combat.json';
import { TICK_MS } from '../config';
import {
  CAMERA,
  type Bounds,
  type CameraState,
  clampCamera,
  edgeDirection,
  minZoomFor,
  panByScreen,
  zoomAt,
} from '../render/camera';
import { BuildView } from '../render/buildView';
import { CombatView } from '../render/combatView';
import { EdgeView } from '../render/edgeView';
import { type FigureData, type PoseInput, FigState, loadFigures } from '../render/figure';
import { FigureRenderer } from '../render/figures';
import { drawHorde } from '../render/hordeDraw';
import { bakeTerrain } from '../render/terrain';
import type { BuildWorld, BuildingsData } from '../sim/build';
import { lineCells, upgradeCost } from '../sim/build';
import { Stock } from '../sim/stock';
import type { ClockData } from '../sim/clock';
import type { CombatData } from '../sim/combat';
import { Grid } from '../sim/grid';
import type { Economy, ResourcesData } from '../sim/produce';
import { Sim } from '../sim/sim';
import type { ResearchData } from '../sim/research';
import type { UnlocksData } from '../sim/unlocks';
import type { WavesData } from '../sim/waves';
import { BuildMenu, UPGRADE, reasonText, upgradeText } from './buildMenu';
import { ClockBar } from './clockBar';
import { ResourceBar } from './resourceBar';

/** Most sim ticks run in one frame, so a long stall (a hidden tab) cannot freeze the game catching up. */
const MAX_TICKS_PER_FRAME = 6;

/** Night tint: colour and the opacity at full darkness (stand-in until Codex's lighting pass). */
const NIGHT_COLOUR = 0x0b1226;
const NIGHT_ALPHA = 0.55;

/** The play scene: baked top-down map, the overhead camera (DESIGN §1), the sim and its HUD. */
export class Game extends Phaser.Scene {
  grid!: Grid;
  sim!: Sim;
  world!: BuildWorld;
  economy!: Economy;
  /** Building id being placed, or null. */
  selected: string | null = null;
  private view!: BuildView;
  private menu!: BuildMenu;
  private bar!: ResourceBar;
  private clockBar!: ClockBar;
  private figData!: FigureData;
  private figures!: FigureRenderer;
  private edges!: EdgeView;
  private shotsView!: CombatView;
  private tint!: Phaser.GameObjects.Rectangle;
  private announceKey = -1;
  private endShown = false;
  private readonly pin: PoseInput = { x: 0, y: 0, facing: 0, state: FigState.walk, phase: 0, t: 0, speed: 0, seed: 0 };
  private tickAcc = 0;
  private stockKey = '';
  private researchDone: string | null = null;
  /** Cell where a wall drag started, or null. */
  private dragFrom: { cx: number; cy: number } | null = null;
  private lastPreviewKey = '';
  private bounds!: Bounds;
  private keys!: Record<'up' | 'down' | 'left' | 'right', Phaser.Input.Keyboard.Key>;
  private dragging = false;
  /** True while the pointer is inside the canvas; edge pan must not fire from a stale position. */
  private pointerInside = false;

  constructor() {
    super('Game');
  }

  create(): void {
    this.grid = Grid.fromData(map01);
    bakeTerrain(this, this.grid);
    this.figData = loadFigures(figuresJson);
    const speeds = this.figData.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
    const seedParam = Number(new URLSearchParams(window.location.search).get('seed'));
    const seed = Number.isFinite(seedParam) && seedParam > 0 ? seedParam : Math.floor(Math.random() * 2 ** 32);
    this.sim = new Sim(
      this.grid,
      {
        buildings: buildingsJson as BuildingsData,
        resources: resourcesJson as unknown as ResourcesData,
        clock: clockJson as ClockData,
        waves: wavesJson as unknown as WavesData,
        combat: combatJson as CombatData,
        unlocks: unlocksJson as unknown as UnlocksData,
        research: researchJson as unknown as ResearchData,
        speeds,
      },
      seed,
    );
    this.selected = null;
    this.dragFrom = null;
    this.lastPreviewKey = '';
    this.world = this.sim.world;
    this.economy = this.sim.economy;
    this.view = new BuildView(this, this.world);
    this.figures = new FigureRenderer(this, this.figData, this.grid);
    this.tint = this.add.rectangle(0, 0, this.grid.worldWidth, this.grid.worldHeight, NIGHT_COLOUR, 1).setOrigin(0).setDepth(800).setAlpha(0);
    this.shotsView = new CombatView(this);
    this.edges = new EdgeView(this, this.grid.worldWidth, this.grid.worldHeight);
    this.menu = new BuildMenu(this.world, this.sim.unlocks, this.sim.research, (id) => this.select(id));
    this.bar = new ResourceBar(this.economy);
    this.clockBar = new ClockBar(this.sim.clock, this.sim.waves, this.sim.unlocks, this.world);
    this.events.once('shutdown', () => {
      this.menu.destroy();
      this.bar.destroy();
      this.clockBar.destroy();
      this.figures.destroy();
      this.shotsView.destroy();
    });
    if (window.lp) {
      const { clock, waves, combat, repair, run, unlocks, research } = this.sim;
      window.lp.state = { world: this.world, economy: this.economy, clock, waves, combat, repair, run, unlocks, research };
      window.lp.step = (n: number) => this.sim.runTicks(n);
    }

    const { width: viewW, height: viewH } = this.scale;
    const worldW = this.grid.worldWidth;
    const worldH = this.grid.worldHeight;
    this.bounds = {
      viewW,
      viewH,
      worldW,
      worldH,
      minZoom: minZoomFor(viewW, viewH, worldW, worldH),
      maxZoom: CAMERA.maxZoom,
    };

    const kb = this.input.keyboard!;
    this.keys = {
      up: kb.addKey(Phaser.Input.Keyboard.KeyCodes.W),
      down: kb.addKey(Phaser.Input.Keyboard.KeyCodes.S),
      left: kb.addKey(Phaser.Input.Keyboard.KeyCodes.A),
      right: kb.addKey(Phaser.Input.Keyboard.KeyCodes.D),
    };

    // Start centred on the Headquarters at a mid zoom.
    const hq = this.world.headquarters;
    const half = (hq.def.size * this.grid.cell) / 2;
    this.applyCamera(clampCamera({ x: hq.cx * this.grid.cell + half, y: hq.cy * this.grid.cell + half, zoom: 1 }, this.bounds));

    kb.on('keydown', (e: KeyboardEvent) => {
      if (e.key === 'Escape') this.select(null);
      const clock = this.sim.clock;
      if (e.key === ' ') clock.togglePause();
      else if (e.key === '-' || e.key === '_') clock.setSpeedLevel(clock.speedLevel - 1);
      else if (e.key === '+' || e.key === '=') clock.setSpeedLevel(clock.speedLevel + 1);
      const n = Number(e.key);
      if (n >= 1 && n <= 9) {
        const id = this.menu.idForKey(n);
        if (id) this.select(id);
      }
    });
    this.input.on('pointerdown', (p: Phaser.Input.Pointer) => this.onDown(p));
    this.endShown = false;

    this.input.on('wheel', (p: Phaser.Input.Pointer, _over: unknown, _dx: number, dy: number) => {
      const factor = dy < 0 ? CAMERA.zoomStep : 1 / CAMERA.zoomStep;
      this.applyCamera(zoomAt(this.camState(), factor, p.x, p.y, this.bounds));
    });
    this.input.on('pointermove', (p: Phaser.Input.Pointer) => {
      this.pointerInside = true;
      if (p.middleButtonDown()) {
        this.dragging = true;
        this.applyCamera(panByScreen(this.camState(), -(p.x - p.prevPosition.x), -(p.y - p.prevPosition.y), this.bounds));
      }
    });
    this.input.on('pointerup', (p: Phaser.Input.Pointer) => {
      this.dragging = false;
      this.onUp(p);
    });
    this.input.on('gameout', () => {
      this.pointerInside = false;
    });
    this.input.on('gameover', () => {
      this.pointerInside = true;
    });
  }

  /** Picks a building to place (null cancels); the territory shows while one is picked. */
  select(id: string | null): void {
    if (id === UPGRADE ? !this.menu.upgradeOpen() : id && !this.sim.unlocks.has(id)) {
      this.menu.say(this.menu.lockText(id!));
      return;
    }
    this.selected = id;
    if (!id) this.view.showPreview(null);
    this.dragFrom = null;
    this.lastPreviewKey = '';
    this.menu.refresh(id);
  }

  /** The footprint's top-left cell for a pointer, centring even-sized buildings on the pointer. */
  private footprint(p: Phaser.Input.Pointer, size: number): { cx: number; cy: number } {
    const w = this.cameras.main.getWorldPoint(p.x, p.y);
    const cell = this.grid.cell;
    return { cx: Math.floor(w.x / cell - size / 2 + 0.5), cy: Math.floor(w.y / cell - size / 2 + 0.5) };
  }

  private onDown(p: Phaser.Input.Pointer): void {
    if (p.rightButtonDown()) return this.select(null);
    if (!p.leftButtonDown() || !this.selected) return;
    if (this.selected === UPGRADE) {
      this.dragFrom = this.footprint(p, 1); // click or drag over walls
      return;
    }
    const def = this.world.defs.get(this.selected)!;
    const at = this.footprint(p, def.size);
    if (def.line) {
      this.dragFrom = at;
      return;
    }
    const result = this.world.place(def.id, at.cx, at.cy);
    if (typeof result === 'string') this.menu.say(reasonText(result));
    else this.menu.refresh(this.selected);
  }

  private onUp(p: Phaser.Input.Pointer): void {
    if (!this.dragFrom || !this.selected) return;
    if (this.selected === UPGRADE) {
      const end = this.footprint(p, 1);
      const cells = lineCells(this.dragFrom.cx, this.dragFrom.cy, end.cx, end.cy);
      this.dragFrom = null;
      const { done, fail } = this.world.upgradeLine(cells);
      if (done === 0) this.menu.say(upgradeText(fail ?? 'none'));
      else if (fail === 'cost') this.menu.say(`Upgraded ${done}; not enough resources for the rest`);
      this.lastPreviewKey = '';
      this.menu.refresh(this.selected);
      return;
    }
    const def = this.world.defs.get(this.selected)!;
    const to = this.footprint(p, def.size);
    const cells = lineCells(this.dragFrom.cx, this.dragFrom.cy, to.cx, to.cy);
    this.dragFrom = null;
    const placed = this.world.placeLine(def.id, cells);
    if (placed === 0) this.menu.say(reasonText(this.world.check(def.id, to.cx, to.cy) ?? 'cost'));
    else if (placed < cells.length) this.menu.say(`Placed ${placed} of ${cells.length}`);
    this.lastPreviewKey = '';
    this.menu.refresh(this.selected);
  }

  private updatePreview(): void {
    if (!this.selected) {
      if (this.lastPreviewKey !== '') this.view.showPreview(null);
      this.lastPreviewKey = '';
      return;
    }
    const upgrading = this.selected === UPGRADE;
    // A wall placement builds the best researched tier, so the preview prices that one.
    const def = this.world.bestDef(upgrading ? 'wall' : this.selected)!;
    const p = this.input.activePointer;
    if (!this.pointerInside) {
      this.lastPreviewKey = '';
      return this.view.showPreview(null);
    }
    const at = this.footprint(p, upgrading ? 1 : def.size);
    const key = `${this.selected}:${at.cx},${at.cy}:${this.dragFrom?.cx},${this.dragFrom?.cy}:${this.world.version}:${this.stockKey}`;
    if (key === this.lastPreviewKey) return;
    this.lastPreviewKey = key;
    const cells = this.dragFrom ? lineCells(this.dragFrom.cx, this.dragFrom.cy, at.cx, at.cy) : [[at.cx, at.cy] as [number, number]];
    const budget = new Stock(this.world.stock, this.world.stock.cap);
    let stopped = false;
    this.view.showPreview(def, cells.map(([cx, cy]) => {
      // The line tools skip invalid sites and stop spending after the first unaffordable segment.
      const fail = upgrading ? this.world.checkUpgrade(cx, cy) : this.world.check(def.id, cx, cy);
      if (fail === 'cost') stopped = true;
      if (fail || stopped) return { cx, cy, ok: false };
      const cost = upgrading ? upgradeCost(this.world.buildingAt(cx, cy)!.def, def) : def.cost;
      const ok = budget.pay(cost);
      stopped = !ok;
      return { cx, cy, ok };
    }));
  }

  update(_time: number, delta: number): void {
    // Game time runs at the clock's speed: 0 while paused, 1x to 3x otherwise (building still works).
    const clock = this.sim.clock;
    const scaled = delta * clock.speed;
    this.tickAcc += scaled;
    let ticks = 0;
    while (this.tickAcc >= TICK_MS && ticks < MAX_TICKS_PER_FRAME) {
      this.sim.step();
      this.tickAcc -= TICK_MS;
      ticks++;
    }
    if (this.tickAcc >= TICK_MS) this.tickAcc = 0; // dropped the backlog
    this.drawZombies(scaled / 1000, this.tickAcc / TICK_MS);
    this.shotsView.update(this.sim.combat.drainShots(), scaled / 1000);
    this.tint.setAlpha(clock.darkness * NIGHT_ALPHA);
    const waves = this.sim.waves;
    if (waves.announceVersion !== this.announceKey) {
      this.announceKey = waves.announceVersion;
      this.edges.show(waves.announced?.edges ?? []);
    }
    this.clockBar.update();
    if (this.sim.run.over && !this.endShown) {
      this.endShown = true;
      this.scene.launch('End', this.sim.run.stats());
    }
    const st = this.world.stock;
    const key = `${st.wood}|${st.scrap}|${st.food}|${this.sim.unlocks.version}`;
    if (key !== this.stockKey) {
      this.stockKey = key;
      this.menu.refresh(this.selected);
    }
    this.menu.updateResearch();
    if (this.sim.research.lastDone !== this.researchDone) {
      this.researchDone = this.sim.research.lastDone;
      const name = this.sim.research.items.find((i) => i.id === this.researchDone)?.name;
      if (name) this.menu.say(`Researched: ${name}`);
    }
    this.bar.update();
    this.view.update(this.selected !== null, this.economy.towersIdle);

    this.updatePreview();
    let dx = (this.keys.right.isDown ? 1 : 0) - (this.keys.left.isDown ? 1 : 0);
    let dy = (this.keys.down.isDown ? 1 : 0) - (this.keys.up.isDown ? 1 : 0);
    if (dx === 0 && dy === 0 && !this.dragging && this.pointerInside) {
      const p = this.input.activePointer;
      const edge = edgeDirection(p.x, p.y, this.bounds.viewW, this.bounds.viewH, CAMERA.edgeMargin);
      dx = edge.x;
      dy = edge.y;
    }
    if (dx === 0 && dy === 0) return;
    const step = (CAMERA.panSpeed * delta) / 1000;
    const len = Math.hypot(dx, dy);
    this.applyCamera(panByScreen(this.camState(), (dx / len) * step, (dy / len) * step, this.bounds));
  }

  private drawZombies(frameDt: number, alpha: number): void {
    const waves = this.sim.waves;
    this.figures.begin(this.cameras.main);
    drawHorde(this.figures, this.figData, waves.horde, this.pin, frameDt, alpha);
    drawHorde(this.figures, this.figData, waves.wanderers, this.pin, frameDt, alpha);
    this.figures.end();
  }

  private camState(): CameraState {
    const cam = this.cameras.main;
    // Phaser scroll is relative to the view centre: centerOn(x, y) sets scroll = (x - w/2, y - h/2).
    return { x: cam.scrollX + cam.width / 2, y: cam.scrollY + cam.height / 2, zoom: cam.zoom };
  }

  private applyCamera(c: CameraState): void {
    const cam = this.cameras.main;
    cam.setZoom(c.zoom);
    cam.centerOn(c.x, c.y);
  }
}
