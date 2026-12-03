import { GAME_FONT } from '../render/font';
import Phaser from 'phaser';
import base from '../data/base1.json';
import story from '../data/story.json';
import m02 from '../data/missions/m02.json';
import { type P, circlePoints, conePolygon, ringLook, survivorCone } from '../render/cones';
import { type ClickTarget, cursorFor, finishCursor, resolveClick } from '../render/click';
import { NOISE_DASH, dashSegments, hungerLabel } from '../render/cues';
import { tileToWorld, worldBounds, worldToTile, worldToTileF } from '../render/iso';
import { type Fadable, Occlusion } from '../render/occlude';
import { type Offset, easeOffsets, spreadOffsets } from '../render/spread';
import { EnemyHighlight } from '../render/highlight';
import { Ghosts, HoverOutline } from '../render/outline';
import { addSprite, anchorOf, boxOf, isFinalKey } from '../render/placeholders';
import { BORDER, PROP_KEY, type WallRun, bloodKey, snowKey, bushKey, groundKey, openingKey, pathTiles, fenceRun, wallRun, wallVariantKey, mapTreeKey, estateWallKey, outbuildingDoors } from '../render/terrain';
import { addForestFront, addHousePieces, bakeGround } from './ground';
import { clearingOf, concreteAt, houseDressing, housePieces } from '../render/dressing';
import { changeScene } from './Card';
import { TownView } from '../render/townsfolk';
import { UnitSprite } from '../render/units';
import { WEAPON_LABEL, canFreeFire, finishAvailable, finisherFor, orderFinish, selectWeapon, setFreeFire, unlockGun } from '../sim/abilities';
import { activeWeapon } from '../sim/combat';
import { enemyViewer } from '../sim/ai';
import { BOND_REFUSAL_TEXT, bondAim, bondPlaying, startBond } from '../sim/bond';
import { drawBondAim, followBond } from './bondView';
import { type Campaign, browserStorage, saveCampaign, withCassGun, withCheckpoint, withResume } from '../sim/campaign';
import { type BaseData, type BaseKind, BASE1, baseKindOf } from './baseKind';
import {
  COOK_TICKS,
  FIX_TICKS,
  hungerTicks,
  TICK_HZ,
  type BaseState,
  type PlaceResult,
  type WorkResult,
  addZombie,
  baseButtons,
  checkpointOf,
  cloneBase,
  createBase,
  type HerdEdge,
  edgePoint,
  herdArrow,
  rollBase,
  eat,
  give,
  hungerLevel,
  herdSeconds,
  hungerSeconds,
  HERD_ARRIVE_TICK,
  herdCount,
  HERD_WARN_TICK,
  orderAttack,
  orderCook,
  orderFix,
  orderHold,
  orderMove,
  placeBarricade,
  setStance,
} from '../sim/base';
import { type Base2State, checkpointOf2, createBase2, isBase2, rollSides } from '../sim/base2';
import { BUSH, COVER, TREE, WALL, WATER } from '../sim/grid';
import { type HutState, createHut, isHut } from '../sim/hut';
import { SURVIVOR_NAME, type Survivor, nextStance, riseIn, survivorViewer } from '../sim/mission';
import { options } from '../sim/options';
import { REARM_TICKS, type TrapKind, type TrapResult, orderRearm, orderTrap, trapAt, trapCost, trapTicks } from '../sim/traps';
import type { DialogueLine } from '../sim/dialogue';
import { ACTION_EVENT, type BarModel, HINT_WRAP, SKIP_AFTER_MS, barH, overBar, placeHint } from './ActionBar';
import { pressCard } from '../render/squad';
import { duskLevel, rainLevel } from '../render/atmos';
import { publishAtmos, startAtmos } from './Atmos';
import { darkness, frameTicks, snowLies, turnAt } from '../sim/clock';
import { Feel } from './feelFx';
import { BowView } from './bowView';
import { ViewInput } from './input';
import { DIALOGUE_SCENE, openDialogue } from './Dialogue';
import { INCIDENT_SCENE, openIncident } from './Incident';
import { chooseIncident, incidentView } from '../sim/events';
import { raidNote } from '../sim/raid';
import { openDebrief } from './Debrief';
import { recordRun } from '../sim/records';
import { baseResult, observeStats } from '../sim/stats';
import { bindPause } from './Pause';
import { bindActionKeys, fillHelp } from './actionKeys';
import { highlightAvailable, highlighted } from '../sim/highlight';
import { bindSquad, clearOfSquad, overSquad } from './Squad';
import { HelpButton, overHelp } from './helpButton';
import { CounterRow } from './counters';
import { overBuild } from './BuildMenu';
import { HutBuild, careNote, upkeepNote } from './hutBuild';
import { uiImage } from './kit';
import { placeText, scaleText, sizeBanner, ui } from './uiScale';
import { type Counter, lootCounters } from '../render/uiview';

const STEP_MS = 1000 / TICK_HZ;
const PICK_W = 16; // half-width and height (world px) of a unit's click target
const PICK_H = 44;
const RESTART_MS = 2500;
const BARK_MS = 4000;
const FONT = GAME_FONT;
const STOVE_GLOW = 150; // world px: half the width of the stove's light pool (DESIGN §20)

const NOISE_COLOR: Record<string, number> = { step: 0xd8d8d0, shot: 0xe0a45a, lure: 0x8fb4d8, alarm: 0xd85a4a, can: 0xc8a0e0 };
const TRAP_REFUSED: Record<Exclude<TrapResult, 'ok'>, string> = {
  invalid: 'Nothing to do there',
  blocked: 'Cannot build a trap there',
  scrap: 'Not enough scrap',
};
const TRAP_NAME: Record<TrapKind, string> = { spike: 'spike pit', can: 'noise can' };
const PLACE_REFUSED: Record<Exclude<PlaceResult, 'ok'>, string> = {
  blocked: 'Cannot build there',
  occupied: 'Someone is standing there',
  scrap: 'Not enough scrap',
};
const WORK_REFUSED: Record<Exclude<WorkResult, 'ok'>, string> = {
  invalid: 'Nothing to do there',
  scrap: 'Not enough scrap',
  food: 'No food to cook',
  meal: 'Already holding a meal',
};

type Pending = null | 'hold' | 'build' | 'fix' | 'bond' | 'finish' | TrapKind;
type Ord =
  | { type: 'move'; ids: string[]; to: [number, number] }
  | { type: 'hold'; id: string; toward: [number, number] }
  | { type: 'attack'; ids: string[]; target: string }
  | { type: 'build'; at: [number, number] }
  | { type: 'fix'; id: string; opening: string }
  | { type: 'cook'; id: string }
  | { type: 'trap'; id: string; kind: TrapKind; at: [number, number] }
  | { type: 'rearm'; id: string; trap: string }
  | { type: 'eat'; id: string }
  | { type: 'give'; id: string }
  | { type: 'zombie'; at: [number, number] }
  | { type: 'bond'; at: [number, number] }
  | { type: 'finish'; id: string; body: string };

const name = (u: Survivor): string => SURVIVOR_NAME[u.kind]; // player-visible: Cass, Eli (DESIGN §5)
export type { BaseData } from './baseKind';
const clock = (sec: number): string => `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`;

/**
 * Base 1 scene (DESIGN §12, §13, §17): the house from Mission 1 as a home. Left-click selects a survivor,
 * attacks a zombie, cooks at the stove, fixes a broken opening or walks (the run key held makes any order run), drag
 * box-selects, right-click only cancels, V hold, B barricade, X fix a
 * broken window or door; with food on also K cook, E eat, Q give. All rules live in `src/sim/base.ts`.
 * It also plays Base 2 (DESIGN §25), Theo's house against three raider waves (`src/sim/base2.ts`). What differs
 * between the bases (map, looks, texts, rules hooks) is their `BaseKind` in `./baseKind.ts`.
 */
export class BaseScene extends Phaser.Scene {
  private n = 32;
  private state!: BaseState;
  private fx!: Phaser.GameObjects.Graphics;
  private bars!: Phaser.GameObjects.Graphics;
  private hover!: Phaser.GameObjects.Image;
  private ping!: Phaser.GameObjects.Image;
  private view!: ViewInput;
  private feel!: Feel;
  private bow!: BowView; // arrows on the ground and Ray's Tracker marks (DESIGN §5)
  private units = new Map<string, UnitSprite>();
  private town!: TownView; // the hut's townsfolk (DESIGN §28 *People*)
  private build: HutBuild | null = null; // the hut's building controls (DESIGN §28 *Buildings*)
  private bodySprites = new Map<string, Phaser.GameObjects.Image>();
  private blockSprites = new Map<string, Phaser.GameObjects.Image>();
  private openSprites = new Map<string, Phaser.GameObjects.Image>();
  private openRuns = new Map<string, WallRun>();
  private trapSprites = new Map<string, Phaser.GameObjects.Image>();
  private stoveSprite: Phaser.GameObjects.Image | null = null; // drawn only with food on
  private occlusion!: Occlusion<Fadable>;
  /** The baked ground, and whether it shows snow (the hut, from the first snow on: DESIGN §28 *Winter*). */
  private groundTex: Phaser.GameObjects.RenderTexture[] = [];
  private snowy = false;
  private bakeWorldGround: (snowy: boolean) => void = () => {};
  /** Felled trees already taken off the map, and the tick of the last meal note (the hut). */
  private felledCount = 0;
  private noteTick = -1;
  private openFade = new Map<string, number>(); // the wall fade of a fixed door or window, by opening id
  private outline!: HoverOutline;
  private ghosts!: Ghosts;
  private marks!: EnemyHighlight; // Theo's enemy highlight (DESIGN §5)
  private highlight = false; // its toggle; off at every scene start
  private openLabels = new Map<string, Phaser.GameObjects.Text>();
  private stoveLabel: Phaser.GameObjects.Text | null = null;
  private decalCount = 0;
  private saidSeen = 0;
  private eventsSeen = 0;
  private won = false;
  private herdLabel!: Phaser.GameObjects.Text;
  private prev = new Map<string, [number, number]>();
  private spread = new Map<string, Offset>(); // raiders drawn apart (DESIGN §25): looks and picking only
  private selected = new Set<string>();
  private squad!: { publish: () => void };
  private pending: Pending = null;
  private paused = false;
  private acc = 0;
  /** Sim speed, 1x, 2x or 3x; only a base with a clock changes it. */
  private speed = 1;
  private endedAt = 0;
  private toastText = '';
  private toastUntil = 0;
  private kind: BaseKind = BASE1;
  /** Base 2: its save and checkpoint flow still differ (one checkpoint per wave, DESIGN §25). */
  private get second(): boolean {
    return this.kind.stage === 'base2';
  }
  private checkpoint2: Base2State | null = null; // Base 2's state at the start of the latest repair gap, also in the save
  private riseLabels = new Map<string, Phaser.GameObjects.Text>();

  constructor() {
    super('Base');
  }

  create(data?: BaseData): void {
    this.kind = baseKindOf(data);
    this.sys.settings.data = {}; // Phaser keeps start data across starts: Base 1 starts with none
    const from = this.registry.get('campaign') as Campaign | null | undefined;
    // A saved herd checkpoint (taken at the warning) is where Base 1 resumes: Retry, Continue (DESIGN §12, §18).
    const resume = !this.second && from?.stage === 'base1' ? from.checkpoint : null;
    // A fresh start or restart rolls the roamer layout and the herd's edge (DESIGN §12, §21); a checkpoint keeps its own level, layout and edge.
    const fresh = { difficulty: options().difficulty, ...rollBase() };
    // Base 2 resumes at its latest wave checkpoint: Retry, and Continue from the save (DESIGN §25, §18).
    const saved2 = this.second && from?.stage === 'base2' && from.checkpoint && isBase2(from.checkpoint) ? from.checkpoint : null;
    const retry = this.second ? (data?.retry === true ? (this.checkpoint2 ?? saved2) : data?.restart === true ? null : saved2) : null;
    if (this.kind.stage === 'hut') this.state = this.newHut(from?.stage === 'hut' ? from : null, data);
    else if (this.second) this.state = retry ? cloneBase(retry) : this.newBase2(from ?? null);
    else this.state = resume ? cloneBase(resume) : createBase(from?.stage === 'base1' ? { food: from.food, scrap: from.scrap, ammo: from.ammo, cassGun: from.cassGun, start: from.start, ...fresh } : fresh);
    if (this.second) this.checkpoint2 = cloneBase(this.state) as Base2State;
    this.n = this.state.grid.size;
    // The day 16 morning is the first retry point; later dawns replace it (tickOnce).
    if (isHut(this.state) && this.state.tick === 0) this.saveCheckpoint(cloneBase(this.state));
    this.units.clear();
    this.town = new TownView(this);
    this.bodySprites.clear();
    this.blockSprites.clear();
    this.openSprites.clear();
    this.openRuns.clear();
    this.openFade.clear();
    this.trapSprites.clear();
    this.openLabels.clear();
    this.riseLabels.clear();
    this.prev.clear();
    this.spread.clear();
    this.selected.clear();
    this.decalCount = 0;
    this.saidSeen = this.state.said.length; // a resumed run does not replay old barks or the warning dialogue
    this.eventsSeen = this.state.events.length;
    this.won = false;
    this.pending = null;
    this.paused = false;
    this.acc = 0;
    this.speed = 1;
    this.endedAt = 0;
    this.toastText = resume || retry ? this.kind.resumeToast(retry?.waves.n ?? 0) : '';
    this.toastUntil = this.toastText ? this.time.now + BARK_MS : 0;

    this.felledCount = 0;
    this.noteTick = isHut(this.state) ? (this.state.upkeep.last?.tick ?? -1) : -1; // a resumed hut does not repeat its last note
    this.drawWorld();
    this.build = isHut(this.state) ? new HutBuild(this, () => this.state as HutState, () => this.n, (m) => this.toast(m)) : null;
    this.outline = new HoverOutline(this);
    this.ghosts = new Ghosts(this);
    this.marks = new EnemyHighlight(this);
    this.highlight = false;
    this.fx = this.add.graphics().setDepth(0.3);
    this.hover = this.add.image(0, 0, 'tile_hover').setOrigin(...anchorOf('tile_hover')).setVisible(false).setDepth(0.5);
    this.ping = this.add.image(0, 0, 'tile_hover').setOrigin(...anchorOf('tile_hover')).setVisible(false).setDepth(0.5).setTint(0xe8e6de);
    this.bars = this.add.graphics().setDepth(850);
    this.sync(1);

    const us = this.state.survivors;
    const mid = tileToWorld(us.reduce((a, u) => a + u.x, 0) / us.length, us.reduce((a, u) => a + u.y, 0) / us.length, this.n);
    this.view = new ViewInput(this, {
      bounds: () => worldBounds(this.n),
      blocked: (p) => this.onBar(p),
      onLeft: (p) => this.leftClick(p),
      onRight: (p) => this.rightClick(p),
      onBox: (a, b) => this.boxSelect(a, b),
    });
    this.view.start(mid.x, mid.y);
    this.feel = new Feel(this, { n: () => this.n, view: () => this.view, sprites: () => this.units, hearth: () => (this.kind.hearth ? this.state.stove : null) });
    this.bow = new BowView(this, () => this.n);
    this.squad = bindSquad(this, {
      units: () => this.state.survivors,
      nameOf: (id) => name(this.state.survivors.find((u) => u.id === id)!),
      hungerOf: !this.state.foodOn ? undefined : (id) => ({ frac: (this.state.hunger[id]?.left ?? 0) / hungerTicks(this.state), level: hungerLevel(this.state, id) }),
      selection: () => this.selected,
      select: (ids) => {
        this.selected = ids;
        this.sync(1);
      },
      centreOn: (id) => {
        const u = this.state.survivors.find((x) => x.id === id)!;
        const w = tileToWorld(u.x, u.y, this.n);
        this.view.centreOn(w.x, w.y - PICK_H / 2);
      },
    });

    // First arrival: Cass takes back her pistol (DESIGN §5). The save keeps it, so a restart or Continue skips the beat.
    if (!this.second && from?.stage === 'base1' && !from.cassGun && !resume) {
      openDialogue(this, story.dialogue.base1Arrival as DialogueLine[], () => {
        unlockGun(this.state, 'fighter');
        const next = withCassGun(from);
        this.registry.set('campaign', next);
        saveCampaign(browserStorage(), next);
      });
    }

    const kb = this.input.keyboard!;
    bindActionKeys(this, {
      freeze: () => this.togglePause(),
      speed1: () => this.setSpeed(1),
      speed2: () => this.setSpeed(2),
      speed3: () => this.setSpeed(3),
      alert: () => this.feel.jump() || this.toast('Nothing is under attack'),
      crouch: () => this.onAction('crouch'),
      hold: () => this.onAction('hold'),
      bond: () => this.onAction('bond'),
      build: () => this.onAction('build'),
      fix: () => this.onAction('fix'),
      cook: () => this.onAction('cook'),
      trap: () => this.onAction('trap'),
      eat: () => this.onAction('eat'),
      give: () => this.onAction('give'),
      finish: () => this.onAction('finish'),
      freefire: () => this.onAction('freefire'),
      highlight: () => this.onAction('highlight'),
      weapon1: () => this.chooseWeapon(0),
      weapon2: () => this.chooseWeapon(1),
      weapon3: () => this.chooseWeapon(2),
    });
    kb.on('keydown', (e: KeyboardEvent) => {
      if (this.state.status !== 'failed' || e.key === 'Escape' || this.endedAt < SKIP_AFTER_MS) return;
      if (!this.retryable()) this.endedAt = RESTART_MS; // before the warning any key restarts
      else if (e.key === 'Enter') this.again(true); // the saved checkpoint is read again by `create`
      else if (e.key === 'r' || e.key === 'R') this.restartFresh();
    });
    bindPause(this, {
      cancelPending: () => {
        const had = this.pending !== null || (this.build?.cancel() ?? false);
        this.pending = null;
        return had;
      },
      failed: () => this.state.status === 'failed',
      restart: () => (this.kind.savesOnQuit && this.retryable() ? this.again(true) : this.restartFresh()), // the hut restarts the day
      quit: () => this.leave(),
      savesOnQuit: () => this.kind.savesOnQuit === true && this.campaign() !== undefined,
      quitNote: () => this.kind.quitNote(this.retryable(), this.heldWave()),
      helpScene: () => this.kind.stage,
      present: () => this.state.survivors.map((u) => u.kind),
      hints: () => this.hints(),
      progress: () => this.kind.progress(this.state),
    });

    startAtmos(this);
    this.scene.launch('BaseHud');
    this.scene.launch('ActionBar');
    this.scene.launch('Squad');
    this.scene.launch('Feel');
    if (this.build) this.scene.launch('BuildMenu');
    this.game.events.on(ACTION_EVENT, this.onAction, this);
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      this.scene.stop('BaseHud');
      this.scene.stop('ActionBar');
      this.scene.stop('Squad');
      this.scene.stop('Feel');
      this.scene.stop('BuildMenu');
      this.game.events.off(ACTION_EVENT, this.onAction, this);
      this.registry.set('m_bar', null);
    });

    if (new URLSearchParams(window.location.search).has('debug')) {
      (window as unknown as { dw?: unknown }).dw = {
        state: this.state,
        step: (k: number) => {
          for (let i = 0; i < k; i++) this.tickOnce();
          this.sync(1);
        },
        orders: (list: Ord[]) => list.forEach((o) => this.debugOrder(o)),
      };
    }
  }

  /**
   * Base 2 from what the survivors have: Mission 2's end (Theo's cache included) and its end tiles (DESIGN §18). A start
   * with any other save (a debug start) takes that save's stock plus the cache.
   */
  private newBase2(from: Campaign | null): Base2State {
    const carry = from?.stage === 'base2' ? { ammo: from.ammo, scrap: from.scrap, start: from.start } : from ? { ammo: from.ammo + m02.cache.ammo, scrap: from.scrap + m02.cache.scrap } : {};
    return createBase2({ ...carry, difficulty: options().difficulty, sides: rollSides() });
  }

  /**
   * The hut (DESIGN §28 *Saves*): Continue takes the save-and-quit state, once, or else this morning's; Retry takes this
   * morning's; a first arrival, or a restart from day 16, starts with what Base 2 left.
   */
  private newHut(from: Campaign | null, data?: BaseData): BaseState {
    const saved = data?.restart === true ? null : ((data?.retry === true ? null : from?.resume) ?? from?.checkpoint ?? null);
    if (from?.resume) {
      const spent = withResume(from, null);
      this.registry.set('campaign', spent);
      saveCampaign(browserStorage(), spent);
    }
    if (saved && isHut(saved)) return cloneBase(saved);
    return createHut({ ...(from ? { food: from.food, scrap: from.scrap, ammo: from.ammo } : {}), difficulty: options().difficulty });
  }

  /** The scene again: from the last checkpoint (`retry`) or from its beginning. */
  private again(retry = false): void {
    this.scene.restart(this.kind.again(retry) satisfies BaseData);
  }

  private hints(): string[] {
    return this.kind.hints(this.state);
  }

  /** The wave the held Base 2 checkpoint is before (0-based). */
  private heldWave(): number {
    return this.checkpoint2?.waves.n ?? 0;
  }

  /**
   * Quit from the pause menu: back to the title. The save already names this scene's start (Continue replays Base 1);
   * the hut also saves its state as it is (DESIGN §28 *Saves*).
   */
  private leave(): void {
    const from = this.campaign();
    if (from && this.kind.savesOnQuit && this.state.status === 'playing') {
      const next = withResume(from, cloneBase(this.state));
      this.registry.set('campaign', next);
      saveCampaign(browserStorage(), next);
    }
    delete (window as unknown as { dw?: unknown }).dw;
    changeScene(this, 'Menu');
  }

  private debugOrder(o: Ord): void {
    const s = this.state;
    switch (o.type) {
      case 'move': orderMove(s, o.ids, o.to); break;
      case 'hold': orderHold(s, o.id, o.toward); break;
      case 'bond': startBond(s, o.at); break;
      case 'attack': orderAttack(s, o.ids, o.target); break;
      case 'build': placeBarricade(s, o.at[0], o.at[1]); break;
      case 'fix': orderFix(s, o.id, o.opening); break;
      case 'cook': orderCook(s, o.id); break;
      case 'trap': orderTrap(s, o.id, o.kind, o.at[0], o.at[1]); break;
      case 'rearm': orderRearm(s, o.id, o.trap); break;
      case 'eat': eat(s, o.id); break;
      case 'give': give(s, o.id); break;
      case 'zombie': addZombie(s, o.at[0], o.at[1]); break;
      case 'finish': orderFinish(s, o.id, o.body); break;
    }
  }

  /** Ground, walls, trees, bushes, the stove (food on) and the labels over the openings. Upright things sort by foot y. */
  private drawWorld(): void {
    const s = this.state;
    const n = this.n;
    const map = this.kind.map;
    const path = pathTiles(map.map);
    const house = map.roof; // the wood floor of the house (the Base has no roof drawn)
    const floor = (x: number, y: number) => x >= house.x && y >= house.y && x < house.x + house.w && y < house.y + house.h && s.grid.tiles[y * n + x] !== WALL;
    const concrete = (x: number, y: number) => concreteAt(map, x, y);
    const clearing = clearingOf(map);
    const ground = (x: number, y: number) => (s.grid.tiles[y * n + x] === WATER ? 'ground_water' : concrete(x, y) ? 'floor_concrete' : floor(x, y) ? 'floor_wood' : groundKey(x, y, n, path));
    const dressing = houseDressing(s.grid, undefined, map);
    this.groundTex = []; // a restarted scene's old textures went with it
    this.bakeWorldGround = (snowy) => {
      for (const rt of this.groundTex) rt.destroy();
      this.groundTex = bakeGround(this, n, ground, dressing, snowy ? snowKey : undefined);
      this.snowy = snowy;
    };
    this.bakeWorldGround(this.kind.clock && snowLies(s.tick));
    this.occlusion = new Occlusion(n, BORDER);
    addForestFront(this, n, this.occlusion);
    for (let y = 0; y < n; y++) {
      for (let x = 0; x < n; x++) {
        const w = tileToWorld(x, y, n);
        const k = s.grid.tiles[y * n + x];
        const prop = this.kind.estate && k === COVER ? (PROP_KEY[map.map[y]![x]!] ?? 'cover') : null; // the estate's own props, not the barricades
        const built = prop !== null && (s.openings.some((o) => o.x === x && o.y === y) || s.barricades.some((b) => b.x === x && b.y === y));
        const key = k === WALL ? (map.walls === 'lodge' ? estateWallKey(map, wallRun(s.grid, x, y), x, y) : wallVariantKey(wallRun(s.grid, x, y), x, y)) : k === TREE ? mapTreeKey(s.grid, x, y, clearing) : k === BUSH ? bushKey(x, y) : built ? null : prop;
        if (!key) continue;
        const img = addSprite(this, key, w.x, w.y, w.y + (k === BUSH ? 1 : 0));
        if (key === 'fence') img.setFlipX(fenceRun(map.map, x, y) === 'sw');
        if (k === WALL || k === TREE) this.occlusion.add(x, y, img, boxOf(key, w.x, w.y));
      }
    }
    // The fence's broken sections (DESIGN §25): looks only, drawn under whoever stands there and under a barricade built on one.
    for (const [x, y] of this.kind.breaches) {
      const w = tileToWorld(x, y, n);
      addSprite(this, 'fence_broken', w.x, w.y, w.y - 1).setFlipX(fenceRun(map.map, x, y) === 'sw');
    }
    for (const o of this.kind.estate ? outbuildingDoors(map) : []) {
      const w = tileToWorld(o.x, o.y, n);
      this.occlusion.add(o.x, o.y, addSprite(this, o.key, w.x, w.y, w.y), boxOf(o.key, w.x, w.y));
    }
    addHousePieces(this, n, housePieces(map), this.occlusion);
    this.stoveSprite = null;
    this.stoveLabel = null;
    if (s.foodOn) {
      const sw = tileToWorld(s.stove.x, s.stove.y, n);
      this.stoveSprite = addSprite(this, 'stove', sw.x, sw.y, sw.y);
      this.stoveLabel = this.add.text(sw.x, sw.y - 40, 'Stove', { fontFamily: FONT, fontSize: '14px', color: '#d8d6ce' }).setOrigin(0.5).setDepth(880).setVisible(!isFinalKey('stove'));
    }
    const [lx, ly] = edgePoint(s.herd.from, n, 4.2); // the label sits just inside the arrow
    const aw = tileToWorld(lx, ly, n);
    this.herdLabel = this.add.text(aw.x, aw.y, '', { fontFamily: FONT, fontSize: '16px', color: '#ff8a78', backgroundColor: '#1d201cb0', padding: { x: 6, y: 3 } }).setOrigin(0.5).setDepth(880).setVisible(false);
    for (const o of s.openings) {
      const w = tileToWorld(o.x, o.y, n);
      const run = wallRun(s.grid, o.x, o.y);
      this.openRuns.set(o.id, run);
      this.openSprites.set(o.id, addSprite(this, openingKey(o.kind, run, o.fixed, this.kind.walls), w.x, w.y, w.y));
      // A fixed door or window stands as tall as a wall, so it fades like one (syncBlockers applies the fade).
      this.occlusion.add(o.x, o.y, { setAlpha: (a: number) => this.openFade.set(o.id, a) }, boxOf(openingKey(o.kind, run, true, this.kind.walls), w.x, w.y));
      this.openLabels.set(o.id, this.add.text(w.x, w.y - 34, '', { fontFamily: FONT, fontSize: '14px', color: '#e0806a' }).setOrigin(0.5).setDepth(880));
    }
  }

  private at(u: { id: string; x: number; y: number }, frac: number): [number, number] {
    const p = this.prev.get(u.id) ?? [u.x, u.y];
    return [p[0] + (u.x - p[0]) * frac, p[1] + (u.y - p[1]) * frac];
  }

  /** Where a unit's figure is drawn: its tile point, moved aside for a raider who shares the spot. */
  private drawnAt(u: { id: string; x: number; y: number }, frac: number): [number, number] {
    const [x, y] = this.at(u, frac);
    const o = this.spread.get(u.id);
    return o ? [x + o.dx, y + o.dy] : [x, y];
  }

  private easeSpread(frac: number, dt: number): void {
    const places = this.state.enemies
      .filter((e) => e.kind === 'human' && e.hp > 0)
      .map((e) => {
        const [x, y] = this.at(e, frac);
        return { id: e.id, x, y };
      });
    this.spread = easeOffsets(this.spread, spreadOffsets(places), dt);
  }

  private unitSprite(u: Survivor | BaseState['enemies'][number]): UnitSprite {
    let sp = this.units.get(u.id);
    if (!sp) {
      const ring = u.side === 'survivor' ? this.add.image(0, 0, 'tile_hover').setOrigin(...anchorOf('tile_hover')).setVisible(false).setDepth(0.5).setTint(0xe8e6de) : undefined;
      sp = new UnitSprite(this, u, ring);
      this.units.set(u.id, sp);
    }
    return sp;
  }

  /** Puts every sprite at its tile, `frac` of the way from the last tick to this one. */
  private sync(frac: number): void {
    const s = this.state;
    const n = this.n;
    for (const u of [...s.survivors, ...s.enemies]) {
      const sp = this.unitSprite(u);
      const drawn = sp.update(u, s.tick, frac);
      sp.ring?.setVisible(false);
      if (!drawn) {
        sp.showCue(u, false, 0, 0);
        continue;
      }
      const [x, y] = this.drawnAt(u, frac);
      const w = tileToWorld(x, y, n);
      sp.body.setPosition(w.x, w.y).setDepth(w.y);
      sp.showCue(u, true, w.x, w.y);
      if (u.hp <= 0) sp.body.clearTint();
      else if (u.side === 'survivor') {
        sp.ring?.setPosition(w.x, w.y).setVisible(this.selected.has(u.id));
      } else if (u.ai.mode === 'chase') sp.body.setTint(0xff8a78);
      else if (u.ai.mode === 'investigate') sp.body.setTint(0xf0dc8a);
      else sp.body.clearTint();
    }
    for (const b of s.bodies) {
      let img = this.bodySprites.get(b.id);
      if (!img) {
        img = addSprite(this, 'body', 0, 0);
        this.bodySprites.set(b.id, img);
      }
      const w = tileToWorld(b.x, b.y, n);
      const shown = !this.units.get(b.id)?.dying;
      img.setPosition(w.x, w.y).setDepth(w.y - 1).setVisible(shown);
      this.syncRiseLabel(b, shown, w.x, w.y);
    }
    this.dropGoneBodies();
    this.dropGoneUnits();
    for (; this.decalCount < s.decals.length; this.decalCount++) {
      const d = s.decals[this.decalCount]!;
      const w = tileToWorld(d.x, d.y, n);
      addSprite(this, bloodKey(d.x, d.y), w.x, w.y, 0.2);
    }
    if (isHut(s)) {
      this.town.sync(s.town, frac, n, s.tick);
      this.syncHut(s);
    }
    this.build?.sync();
    this.syncBlockers();
    this.syncHighlight(frac);
  }

  /** The faint countdown over a body that will rise as a zombie (DESIGN §26); none over one that never will. */
  private syncRiseLabel(b: BaseState['bodies'][number], shown: boolean, x: number, y: number): void {
    const left = riseIn(this.state, b);
    let label = this.riseLabels.get(b.id);
    if (left === null) {
      label?.destroy();
      this.riseLabels.delete(b.id);
      return;
    }
    if (!label) {
      label = this.add.text(0, 0, '', { fontFamily: FONT, fontSize: '14px', color: '#c8d0b8' }).setOrigin(0.5, 1).setAlpha(0.55);
      this.riseLabels.set(b.id, label);
    }
    label.setText(String(left)).setPosition(x, y - 14).setDepth(y + 2).setVisible(shown);
  }

  /** A body that rose loses its sprite and label. */
  private dropGoneBodies(): void {
    if (this.bodySprites.size === this.state.bodies.length) return;
    const ids = new Set(this.state.bodies.map((b) => b.id));
    for (const [id, img] of this.bodySprites) {
      if (ids.has(id)) continue;
      img.destroy();
      this.bodySprites.delete(id);
      this.riseLabels.get(id)?.destroy();
      this.riseLabels.delete(id);
    }
  }

  /** A unit that left the map (a raider gone with its load, H20) loses its sprite. */
  private dropGoneUnits(): void {
    const s = this.state;
    if (this.units.size === s.survivors.length + s.enemies.length) return;
    const ids = new Set([...s.survivors, ...s.enemies].map((u) => u.id));
    for (const [id, sp] of this.units) {
      if (ids.has(id)) continue;
      sp.destroy();
      this.units.delete(id);
    }
  }

  /** The body about to rise under a world point, for Finish. */
  private riserAt(wp: { x: number; y: number }): string | null {
    let best: string | null = null;
    let bd = Infinity;
    for (const b of this.state.bodies) {
      if (b.riseAt === undefined) continue;
      const w = tileToWorld(b.x, b.y, this.n);
      const dx = Math.abs(wp.x - w.x);
      const dy = Math.abs(wp.y - w.y);
      if (dx <= 24 && dy <= 14 && dx + dy < bd) [bd, best] = [dx + dy, b.id];
    }
    return best;
  }

  /** One sprite per barricade segment and per fixed opening; damage fades it; a broken one disappears. */
  private syncBlockers(): void {
    const s = this.state;
    const live = new Set<string>();
    for (const b of isHut(s) ? [] : s.barricades) {
      // the hut's barricades are its walls and shut gates, drawn as buildings (scenes/hutBuild.ts)
      const key = `${b.x},${b.y}`;
      live.add(key);
      let img = this.blockSprites.get(key);
      if (!img) {
        const w = tileToWorld(b.x, b.y, this.n);
        img = addSprite(this, 'barricade', w.x, w.y, w.y);
        this.blockSprites.set(key, img);
      }
      img.setAlpha(0.45 + (0.55 * b.hp) / base.fix.hp);
    }
    // A door or window is one piece, broken or fixed; its damage fades it like a barricade's.
    for (const o of s.openings) {
      const img = this.openSprites.get(o.id)!;
      img.setTexture(openingKey(o.kind, this.openRuns.get(o.id)!, o.fixed, this.kind.walls)).setAlpha(o.fixed ? (0.45 + (0.55 * o.hp) / base.fix.hp) * (this.openFade.get(o.id) ?? 1) : 1);
    }
    this.syncTraps();
    for (const [key, img] of this.blockSprites) {
      if (live.has(key)) continue;
      img.destroy();
      this.blockSprites.delete(key);
    }
    // The text labels go once the broken piece has final art (art/STYLE.md *Labels*).
    for (const o of s.openings) {
      const label = o.fixed || isFinalKey(openingKey(o.kind, this.openRuns.get(o.id)!, false, this.kind.walls)) ? '' : o.kind === 'door' ? 'Broken door' : 'Broken window';
      this.openLabels.get(o.id)?.setText(label);
    }
  }

  /** One sprite per trap: an armed or spent spike pit, a noise can (dimmed while it cools down). */
  private syncTraps(): void {
    const live = new Set<string>();
    for (const t of this.state.traps) {
      live.add(t.id);
      let img = this.trapSprites.get(t.id);
      if (!img) {
        const w = tileToWorld(t.x, t.y, this.n);
        img = addSprite(this, t.kind === 'spike' ? 'spike_armed' : 'noise_can', w.x, w.y, t.kind === 'spike' ? 0.4 : w.y);
        this.trapSprites.set(t.id, img);
      }
      if (t.kind === 'spike') img.setTexture(t.armed ? 'spike_armed' : 'spike_spent');
      else img.setAlpha(t.cooldown > 0 ? 0.5 : 1);
    }
    for (const [id, img] of this.trapSprites) {
      if (live.has(id)) continue;
      img.destroy();
      this.trapSprites.delete(id);
    }
  }

  /** Walls and trees in front of a survivor fade; a selected survivor behind one shows through, outlined (art/STYLE.md *Occlusion*). */
  private seeThrough(dt: number): void {
    const alive = this.state.survivors.filter((u) => u.hp > 0);
    const covered = this.occlusion.update(alive.map((u) => ({ x: u.x, y: u.y })), dt);
    for (const u of this.state.survivors) {
      const i = alive.indexOf(u);
      this.ghosts.show(u.id, i >= 0 && covered[i] && this.selected.has(u.id) ? this.units.get(u.id)!.body : null);
    }
  }

  /** The world labels (stove, herd countdown, broken openings) follow the text size option too. */
  private scaleLabels(): void {
    if (this.stoveLabel) scaleText(this.stoveLabel, 12);
    scaleText(this.herdLabel, 16, 6, 3);
    for (const l of this.openLabels.values()) scaleText(l, 12);
  }

  /** Every living enemy marked while the highlight is on, under a roof too (DESIGN §5). */
  private syncHighlight(frac: number): void {
    this.marks.sync(this.highlight ? highlighted(this.state) : [], (e) => this.units.get(e.id)!.body, (e) => tileToWorld(...this.drawnAt(e, frac), this.n));
  }

  private tickOnce(): void {
    for (const u of [...this.state.survivors, ...this.state.enemies]) this.prev.set(u.id, [u.x, u.y]);
    const s = this.state;
    if (isHut(s)) this.town.remember(s.town);
    this.kind.step(s);
    observeStats(s); // before the checkpoint, so a retry keeps the counters (DESIGN §21)
    if (isBase2(s)) {
      // one checkpoint at the start of each repair gap (DESIGN §25), kept in the save too
      const cp = s.waves.n !== this.checkpoint2?.waves.n ? checkpointOf2(s) : null;
      if (cp) {
        this.checkpoint2 = cp;
        this.saveCheckpoint(cp);
      }
    } else if (isHut(s)) {
      if (s.status === 'playing' && turnAt(s.tick) === 'dawn') this.saveCheckpoint(cloneBase(s)); // the dawn save
    } else if (s.herd.warned) this.takeCheckpoint();
  }

  /** The campaign being played, or undefined when this base was started without one (a debug start). */
  private campaign(): Campaign | undefined {
    const c = this.registry.get('campaign') as Campaign | null | undefined;
    return c?.stage === this.kind.stage ? c : undefined;
  }

  /** The whole Base state at the herd warning goes into the save, once (DESIGN §12, §18). */
  private takeCheckpoint(): void {
    const from = this.campaign();
    const cp = from && !from.checkpoint ? checkpointOf(this.state) : null;
    if (cp) this.saveCheckpoint(cp);
  }

  /** Keeps a checkpoint (or, with null, none) in the save. */
  private saveCheckpoint(cp: BaseState | null): void {
    const from = this.campaign();
    if (!from) return;
    const next = withCheckpoint(from, cp);
    this.registry.set('campaign', next);
    saveCampaign(browserStorage(), next);
  }

  /** A checkpoint is held, so the fail screen offers Retry from it. */
  private retryable(): boolean {
    return this.second ? this.checkpoint2 !== null : this.campaign()?.checkpoint != null;
  }

  /** The base again from its very beginning: the checkpoint goes. */
  private restartFresh(): void {
    if (this.campaign()?.checkpoint) this.saveCheckpoint(null);
    this.again();
  }

  // ---- Drawing the cones, rings, markers and bars each frame ----

  /** While Hold is being aimed, the pointer in tile space (the live cone follows it, DESIGN §13); else null. */
  private aimPoint(): P | null {
    if (!(this.pending === 'hold' && this.canOrder)) return null;
    const p = this.input.activePointer;
    if (this.onBar(p)) return null;
    const w = this.worldOf(p);
    const f = worldToTileF(w.x, w.y, this.n);
    return [f.x, f.y];
  }

  /** While the bond move is being aimed, the pointer in tile space (the circle follows it, DESIGN §23); else null. */
  private bondPoint(): P | null {
    if (!(this.pending === 'bond' && this.canOrder)) return null;
    const p = this.input.activePointer;
    if (this.onBar(p)) return null;
    const w = this.worldOf(p);
    const f = worldToTileF(w.x, w.y, this.n);
    return [f.x, f.y];
  }

  private fill(pts: P[], color: number, alpha: number, outline = 0): void {
    const w = pts.map(([x, y]) => tileToWorld(x, y, this.n));
    this.fx.fillStyle(color, alpha).fillPoints(w, true);
    if (outline > 0) this.fx.lineStyle(1, color, outline).strokePoints(w, true);
  }

  private drawFx(frac: number): void {
    const s = this.state;
    this.fx.clear();
    this.bars.clear();
    const gap = 0.5 + 0.5 * Math.sin(this.time.now / 380); // a broken opening keeps a faint pulsing red marker (art/STYLE.md *Labels*)
    for (const o of s.openings) {
      if (o.fixed) continue;
      const [cx, cy] = [o.x, o.y];
      this.fill([[cx, cy - 0.5], [cx + 0.5, cy], [cx, cy + 0.5], [cx - 0.5, cy]], 0xd0604a, 0.08 + 0.14 * gap, 0.3 + 0.4 * gap);
    }
    const from = this.comingFrom();
    if (from) {
      const pulse = 0.55 + 0.35 * Math.sin(this.time.now / 180); // a pulsing red arrow on that edge, pointing out of the map
      this.fill(herdArrow(from, this.n), 0xd8382a, pulse, 1);
    }
    for (const e of s.enemies) {
      if (e.hp <= 0) continue;
      const [x, y] = this.at(e, frac);
      const v = { ...enemyViewer(e, undefined, s.difficulty), x, y };
      if (e.kind === 'human') {
        this.fill(conePolygon(s.grid, v), 0xe0c040, 0.14, 0.4); // far half: sees standing survivors
        this.fill(conePolygon(s.grid, v, v.range / 2), 0xd04030, 0.22, 0.5); // near half: sees anyone
      } else this.fill(conePolygon(s.grid, v), 0x9a9a92, 0.1, 0.3); // zombie: faint grey sight cone
    }
    const aim = this.aimPoint();
    for (const u of s.survivors) {
      if (u.hp <= 0) continue;
      const [x, y] = this.at(u, frac);
      const v = { ...survivorViewer(u), x, y };
      const cone = survivorCone(s.grid, v, u.order?.type === 'hold', aim && this.selected.has(u.id) ? aim : null);
      if (cone) this.fill(cone, 0x58c070, u.order?.type === 'hold' && !aim ? 0.24 : 0.16, u.order?.type === 'hold' && !aim ? 0.8 : 0.6);
    }
    const bondAt = this.bondPoint();
    if (bondAt) drawBondAim(this.fx, s, this.n, bondAt);
    if (isHut(s)) {
      // the guards' arrows: a short-lived streak, pale when it hits (a code-drawn stand-in)
      for (const q of s.defense.shots) {
        const a = tileToWorld(q.from[0], q.from[1], this.n);
        const b = tileToWorld(q.to[0], q.to[1], this.n);
        const fade = 1 - (s.tick - q.tick) / TICK_HZ;
        this.fx.lineStyle(2, q.hit ? 0xf0e0a8 : 0x8c8a82, 0.9 * fade).lineBetween(a.x, a.y - 30, b.x, b.y - 20);
      }
    }
    for (const r of s.rings) {
      const look = ringLook(r.radius, r.age);
      const w = circlePoints(r.x, r.y, look.r).map(([px, py]) => tileToWorld(px, py, this.n));
      this.fx.lineStyle(2, NOISE_COLOR[r.kind] ?? 0xd8d8d0, look.alpha);
      const dash = options().cues ? NOISE_DASH[r.kind] : NOISE_DASH.step; // DESIGN §19: each noise kind has its own line style
      for (const run of dashSegments(w.map((q): [number, number] => [q.x, q.y]), dash.on, dash.off)) this.fx.strokePoints(run.map(([px, py]) => ({ x: px, y: py })));
    }
    for (const u of s.enemies) {
      if (u.hp <= 0) continue;
      const [x, y] = this.drawnAt(u, frac);
      const w = tileToWorld(x, y, this.n);
      if (u.hp >= u.maxHp) continue; // no life bar over a survivor (DESIGN §17)
      const top = w.y - 52;
      this.bars.fillStyle(0x1a1c19, 0.8).fillRect(w.x - 14, top, 28, 4);
      this.bars.fillStyle(0xc77b6b, 1).fillRect(w.x - 14, top, (28 * u.hp) / u.maxHp, 4);
    }
    for (const u of s.survivors) {
      const o = u.order;
      if (u.hp <= 0 || o?.type !== 'work' || o.left < 0) continue;
      const kind = o.job === 'trap' ? (o.target.startsWith('can') ? 'can' : 'spike') : null;
      const total = o.job === 'fix' ? FIX_TICKS : o.job === 'cook' ? COOK_TICKS : kind ? trapTicks(kind, u.kind) : REARM_TICKS;
      const [x, y] = this.at(u, frac);
      const w = tileToWorld(x, y, this.n);
      this.bars.fillStyle(0x1a1c19, 0.8).fillRect(w.x - 14, w.y - 60, 28, 4);
      this.bars.fillStyle(0xe8c46a, 1).fillRect(w.x - 14, w.y - 60, (28 * (total - o.left)) / total, 4);
    }
  }

  /** The edge the next attackers come from, while it is worth showing: the warned herd, or Base 2's warned wave. */
  private comingFrom(): HerdEdge | null {
    return this.kind.comingFrom(this.state);
  }

  // ---- Input ----

  private worldOf(p: { x: number; y: number }): { x: number; y: number } {
    return this.cameras.main.getWorldPoint(p.x, p.y);
  }

  private tileOf(p: { x: number; y: number }): { x: number; y: number } {
    const wp = this.worldOf(p);
    return worldToTile(wp.x, wp.y, this.n);
  }

  private hit(wp: { x: number; y: number }, x: number, y: number): number {
    const w = tileToWorld(x, y, this.n);
    const dx = Math.abs(wp.x - w.x);
    const dy = w.y - wp.y; // positive above the feet
    if (dx > PICK_W || dy < -8 || dy > PICK_H) return Infinity;
    return dx + Math.abs(dy - PICK_H / 2);
  }

  private unitAt(wp: { x: number; y: number }, list: readonly { id: string; x: number; y: number; hp: number }[]): string | null {
    let best: string | null = null;
    let bd = Infinity;
    for (const u of list) {
      const o = this.spread.get(u.id); // a raider is clicked where it is drawn
      const d = u.hp > 0 ? this.hit(wp, u.x + (o?.dx ?? 0), u.y + (o?.dy ?? 0)) : Infinity;
      if (d < bd) [bd, best] = [d, u.id];
    }
    return best;
  }

  /** The point is on the tile or the sprite standing on it. */
  private onSpot(wp: { x: number; y: number }, x: number, y: number): boolean {
    const w = tileToWorld(x, y, this.n);
    const dy = w.y - wp.y;
    return Math.abs(wp.x - w.x) <= 18 && dy >= -10 && dy <= 30;
  }

  private chosen(): Survivor[] {
    return this.state.survivors.filter((u) => u.hp > 0 && this.selected.has(u.id));
  }

  private nearest(who: Survivor[], x: number, y: number): Survivor | undefined {
    return [...who].sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y))[0];
  }

  private get canOrder(): boolean {
    return !this.paused && this.state.status === 'playing' && !bondPlaying(this.state);
  }

  private toast(msg: string, ms = 1800): void {
    this.toastText = msg;
    this.toastUntil = this.time.now + ms;
  }

  /** The hut's own changes on the map and in the note line: trees the woodcutters felled, and each meal (DESIGN §28 *Food*). */
  private syncHut(s: HutState): void {
    for (; this.felledCount < s.camp.felled.length; this.felledCount++) {
      const [x, y] = s.camp.felled[this.felledCount]!;
      (this.occlusion.take(x, y) as { destroy?: () => void } | undefined)?.destroy?.();
    }
    const last = s.upkeep.last;
    if (last && last.tick !== this.noteTick) {
      this.noteTick = last.tick;
      const care = s.care.last?.tick === last.tick ? careNote(s.care.last) : '';
      this.toast([upkeepNote(last), care].filter(Boolean).join(' · '), 5000);
    }
  }

  /**
   * The hut's event waiting for a choice (DESIGN §28 *Events*): the panel opens over everything (also after a reload
   * mid-event), never over a dialogue; a choice's risks that happened show as a note.
   */
  private showIncident(): void {
    const s = this.state;
    if (!isHut(s) || !s.incidents.open || s.status !== 'playing') return;
    if (this.scene.isActive(INCIDENT_SCENE) || this.scene.isActive(DIALOGUE_SCENE)) return;
    const view = incidentView(s);
    if (!view) return;
    this.pending = null;
    openIncident(this, {
      ...view,
      choose: (i) => {
        const notes = chooseIncident(s, i);
        if (notes === null) return false;
        if (notes.length > 0) this.toast(notes.join(' '), 5000);
        return true;
      },
    });
  }

  /** The pointer is over the action bar or a squad card: the world below ignores it. */
  private onBar(p: Phaser.Input.Pointer): boolean {
    return overBar(this.registry, p.x, p.y, this.scale.width, this.scale.height) || overSquad(this.registry, p.x, p.y) || overHelp(this.registry, p.x, p.y) || (this.build !== null && overBuild(this.registry, p.x, p.y));
  }

  /** The speed keys (DESIGN §28 *Time*); a pause stays a pause. */
  private setSpeed(speed: number): void {
    if (this.kind.clock) this.speed = speed;
  }

  private togglePause(): void {
    if (this.state.status === 'playing') this.paused = !this.paused;
    if (this.paused) this.pending = null;
  }

  private arm(mode: Exclude<Pending, null>): void {
    if (mode === 'bond') {
      const why = bondAim(this.state, [0, 0]).refusal;
      if (why !== null && why !== 'far' && why !== 'empty') return this.toast(BOND_REFUSAL_TEXT[why]);
    }
    if (this.chosen().length === 0) return this.toast('Select a survivor first');
    this.pending = this.pending === mode ? null : mode;
  }

  /** Bar button or its hotkey. Orders are refused while paused or ended. */
  private onAction(id: string): void {
    if (id === 'highlight') {
      if (highlightAvailable(this.state)) this.highlight = !this.highlight; // only a view: free, also while paused
      return;
    }
    if (!this.canOrder) return;
    if (this.build && this.hutBuildKey(id)) return;
    const who = this.chosen();
    if (id.startsWith('weapon:')) {
      const wid = id.slice('weapon:'.length);
      if (who.length === 0 || !who.some((u) => selectWeapon(this.state, u.id, wid))) this.toast(this.state.ammo <= 0 && wid === 'pistol' ? 'Out of ammo' : 'That survivor does not carry it');
    } else if (id === 'hold' || id === 'build' || id === 'fix' || id === 'spike' || id === 'can' || id === 'bond') this.arm(id);
    else if (id === 'finish') {
      if (this.kind.finish && finishAvailable(this.state)) this.arm('finish');
    }
    else if (id === 'trap') {
      // T: spike pit, then noise can, then off (the bar buttons pick a type directly)
      if (this.pending === 'spike') this.arm('can');
      else if (this.pending === 'can') this.pending = null;
      else this.arm('spike');
    }
    else if (id === 'freefire') {
      const armed = who.filter(canFreeFire);
      if (armed.length === 0) return this.toast('Select a survivor with a gun');
      const on = !armed[0]!.freeFire;
      for (const u of armed) setFreeFire(this.state, u.id, on);
      this.toast(on ? 'Free fire on: Hold may use the gun' : 'Free fire off: Hold uses melee only');
    } else if (id === 'crouch') {
      if (who.length === 0) return;
      const next = nextStance(who[0]!.stance);
      for (const u of who) setStance(this.state, u.id, next);
    } else if (!this.state.foodOn) {
      return; // Cook, Eat and Give do nothing with food off
    } else if (id === 'cook') {
      const cook = this.nearest(who, this.state.stove.x, this.state.stove.y);
      if (!cook) return this.toast('Select a survivor first');
      this.report(orderCook(this.state, cook.id));
    } else if (id === 'eat') {
      if (who.length === 0) return this.toast('Select a survivor first');
      if (!who.some((u) => eat(this.state, u.id))) this.toast('Nobody selected is holding a meal');
    } else if (id === 'give') {
      if (who.length === 0) return this.toast('Select a survivor first');
      if (!who.some((u) => give(this.state, u.id))) this.toast('Needs a meal and a survivor without one next to you');
    }
  }

  /**
   * At the hut, B and T (and their bar buttons) lay walls and traps from the Build menu instead of a survivor's
   * barricade and trap orders (DESIGN §28 *Screen*). Returns whether the key was taken.
   */
  private hutBuildKey(id: string): boolean {
    const b = this.build!;
    if (id === 'build') b.arm('wall');
    else if (id === 'spike') b.arm('spike_pit');
    else if (id === 'can') b.arm('noise_can');
    else if (id === 'trap') b.arm(b.placing === 'spike_pit' || b.placing === 'noise_can' ? 'noise_can' : 'spike_pit'); // pit, can, off
    else return false;
    this.pending = null;
    return true;
  }

  /** The trap hint's price: the nearest of the chosen builds, so a mixed selection with different prices names Theo's. */
  private trapPrice(kind: TrapKind): string {
    const who = this.chosen();
    const prices = who.length ? who.map((u) => trapCost(kind, u.kind)) : [trapCost(kind, 'fighter')];
    const low = Math.min(...prices);
    const high = Math.max(...prices);
    if (low === high) return `${low} scrap`;
    return `${high} scrap (${low} if ${who.filter((u) => trapCost(kind, u.kind) === low).map(name).join(' or ')} builds)`;
  }

  private report(r: WorkResult): void {
    if (r !== 'ok') this.toast(WORK_REFUSED[r]);
  }

  /** Keys 1 and 2: the first and second weapon button of the selected survivor. */
  private chooseWeapon(i: number): void {
    const u = this.chosen()[0];
    const b = u ? baseButtons(this.state, u).filter((b) => b.id.startsWith('weapon:'))[i] : undefined;
    if (b) this.onAction(b.id);
  }

  /** What lies under a world point, in click priority: survivor, zombie, stove or broken opening, ground (open map), nothing. */
  private targetAt(wp: { x: number; y: number }): { kind: ClickTarget; id?: string } {
    const sv = this.unitAt(wp, this.state.survivors);
    if (sv) return { kind: 'survivor', id: sv };
    const z = this.unitAt(wp, this.state.enemies);
    if (z) return { kind: 'enemy', id: z };
    const st = this.state.stove;
    if (this.state.foodOn && this.onSpot(wp, st.x, st.y)) return { kind: 'object', id: 'stove' };
    const t = worldToTile(wp.x, wp.y, this.n);
    const o = this.state.openings.find((o) => !o.fixed && ((o.x === t.x && o.y === t.y) || this.onSpot(wp, o.x, o.y)));
    if (o) return { kind: 'object', id: o.id };
    return { kind: t.x < 0 || t.y < 0 || t.x >= this.n || t.y >= this.n ? 'none' : 'ground' };
  }

  /** Left click (DESIGN §1 *Mouse*): select a survivor, attack a zombie, cook at the stove or fix an opening, or walk (the run key held makes any order run). */
  private leftClick(p: Phaser.Input.Pointer): void {
    const wp = this.worldOf(p);
    if (this.build?.placing && this.canOrder) {
      this.build.click(worldToTile(wp.x, wp.y, this.n));
      return;
    }
    if (this.pending && this.canOrder) {
      return this.resolvePending(p, wp);
    }
    const who = this.chosen();
    const target = this.targetAt(wp);
    // a building or site at the hut opens its panel; a unit standing in front of it still takes the click
    if (this.build && target.kind !== 'survivor' && target.kind !== 'enemy' && this.build.click(worldToTile(wp.x, wp.y, this.n))) {
      return;
    }
    const action = resolveClick(target.kind, this.canOrder && who.length > 0);
    const ids = who.map((u) => u.id);
    const run = this.view.runHeld();
    if (action === 'select') {
      this.selected = pressCard(this.state.survivors, this.selected, target.id!, p.event.shiftKey); // Shift adds
      this.sync(1);
    } else if (action === 'attack') {
      orderAttack(this.state, ids, target.id!, run);
    } else if (action === 'use') {
      if (target.id === 'stove') {
        const st = this.state.stove;
        this.report(orderCook(this.state, this.nearest(who, st.x, st.y)!.id, run));
      } else {
        const o = this.state.openings.find((o) => o.id === target.id)!;
        this.report(orderFix(this.state, this.nearest(who, o.x, o.y)!.id, o.id, run));
      }
    } else if (action === 'walk') {
      const t = worldToTile(wp.x, wp.y, this.n);
      if (orderMove(this.state, ids, [t.x, t.y], run).length === 0) return;
      const w = tileToWorld(t.x, t.y, this.n);
      this.ping.setPosition(w.x, w.y).setVisible(true).setAlpha(1);
      this.tweens.killTweensOf(this.ping);
      this.tweens.add({ targets: this.ping, alpha: 0, duration: 500, onComplete: () => this.ping.setVisible(false) });
    }
  }

  /** Hold and Fix end after their click; build stays armed so a fence can be laid segment by segment. */
  private resolvePending(p: Phaser.Input.Pointer, wp: { x: number; y: number }): void {
    const s = this.state;
    const run = this.view.runHeld();
    if (this.pending === 'finish') {
      const body = this.riserAt(wp);
      if (!body) return this.toast('Only a fallen raider about to turn can be finished');
      const u = finisherFor(s, this.chosen(), body);
      if (u && orderFinish(s, u.id, body, run)) this.pending = null;
    } else if (this.pending === 'hold') {
      const f = worldToTileF(wp.x, wp.y, this.n);
      for (const u of this.chosen()) orderHold(s, u.id, [f.x, f.y]);
      this.pending = null;
    } else if (this.pending === 'bond') {
      const f = worldToTileF(wp.x, wp.y, this.n);
      const why = bondAim(s, [f.x, f.y]).refusal;
      if (why !== null) return this.toast(BOND_REFUSAL_TEXT[why]);
      startBond(s, [f.x, f.y]);
      this.pending = null;
    } else if (this.pending === 'build') {
      const t = this.tileOf(p);
      const r = placeBarricade(s, t.x, t.y);
      if (r !== 'ok') this.toast(PLACE_REFUSED[r]);
      else if (s.scrap < base.barricade.cost) this.pending = null;
      this.syncBlockers();
    } else if (this.pending === 'fix') {
      const t = this.tileOf(p);
      const o = s.openings.find((o) => !o.fixed && ((o.x === t.x && o.y === t.y) || this.onSpot(wp, o.x, o.y)));
      if (!o) return this.toast('Click a broken window or door');
      const worker = this.nearest(this.chosen(), o.x, o.y);
      if (!worker) return;
      const r = orderFix(s, worker.id, o.id, run);
      this.report(r);
      if (r === 'ok') this.pending = null;
    } else if (this.pending === 'spike' || this.pending === 'can') {
      const t = this.tileOf(p);
      const worker = this.nearest(this.chosen(), t.x, t.y);
      if (!worker) return;
      const spent = trapAt(s, t.x, t.y);
      const r = spent && spent.kind === 'spike' && !spent.armed ? orderRearm(s, worker.id, spent.id, run) : orderTrap(s, worker.id, this.pending, t.x, t.y, run);
      if (r !== 'ok') this.toast(TRAP_REFUSED[r]);
      else this.pending = null;
    }
  }

  private boxSelect(from: { x: number; y: number }, to: { x: number; y: number }): void {
    const a = this.worldOf(from);
    const b = this.worldOf(to);
    const [x0, x1] = [Math.min(a.x, b.x), Math.max(a.x, b.x)];
    const [y0, y1] = [Math.min(a.y, b.y), Math.max(a.y, b.y)];
    this.selected.clear();
    for (const u of this.state.survivors) {
      const w = tileToWorld(u.x, u.y, this.n);
      const cy = w.y - PICK_H / 2; // the middle of the body
      if (u.hp > 0 && w.x >= x0 && w.x <= x1 && cy >= y0 && cy <= y1) this.selected.add(u.id);
    }
    this.sync(1);
  }

  /** Right-click gives no orders: it only cancels a pending V / B / X / T order (DESIGN §1 *Mouse*). */
  private rightClick(_p: Phaser.Input.Pointer): void {
    this.pending = null;
    this.build?.cancel();
  }

  // ---- Frame ----

  private publish(): void {
    const s = this.state;
    const lines = this.chosen().map((u) => {
      const w = activeWeapon(s, u);
      const bits = [name(u), u.stance, WEAPON_LABEL[w] ?? w];
      if (u.order?.type === 'hold') bits.push('holding');
      if (u.order?.type === 'finish') bits.push('finishing');
      if (u.order?.type === 'work') bits.push(u.order.job === 'fix' ? 'fixing' : u.order.job === 'cook' ? 'cooking' : 'setting a trap');
      if (s.foodOn && s.hunger[u.id]?.meal) bits.push('holding a meal');
      return bits.join('  ·  ');
    });
    const herdLeft = herdSeconds(s);
    const herdText = !s.herd.warned || s.status === 'success' ? '' : herdLeft > 0 ? `Herd in ${clock(herdLeft)}` : s.herd.spawned < herdCount(s) ? 'The herd is coming in!' : 'Kill the herd';
    // The label on the edge: the herd's countdown, or in Base 2 the warned wave's.
    const side = this.comingFrom();
    const edgeText = this.kind.edgeText(s, herdText);
    if (side) {
      const [lx, ly] = edgePoint(side, this.n, 4.2);
      const w = tileToWorld(lx, ly, this.n);
      this.herdLabel.setPosition(w.x, w.y);
    }
    this.herdLabel.setText(edgeText).setVisible(edgeText !== '' && s.status === 'playing');
    this.registry.set('b_counters', this.kind.topBar?.(s, this.speed) ?? lootCounters({ ammo: s.ammo, food: s.foodOn ? s.food : undefined, scrap: s.scrap, herd: herdText }));
    const word = (id: string): string => (options().cues ? hungerLabel(hungerLevel(s, id)).toLowerCase() : ''); // DESIGN §19: colour is not the only signal
    // The hunger icon names the line, so each entry is just the name and the clock: four fit beside the key help (Z82).
    this.registry.set('b_hunger', !s.foodOn ? '' : s.survivors.map((u) => `${name(u)} ${u.hp > 0 ? clock(hungerSeconds(s, u.id)) : 'dead'}${u.hp > 0 && word(u.id) ? ` (${word(u.id)})` : ''}`).join('    '));
    const worst = s.survivors.some((u) => hungerLevel(s, u.id) === 'starving' || hungerLevel(s, u.id) === 'critical') ? '#e0806a' : s.survivors.some((u) => hungerLevel(s, u.id) === 'low') ? '#f0dc8a' : '#a8a69e';
    this.registry.set('b_hunger_color', worst);

    const first = this.chosen()[0];
    const bar: BarModel | null = first
      ? {
          name: name(first),
          hp: first.hp,
          buttons: baseButtons(s, first, this.pending === 'finish' ? null : this.pending).map((b) => ((b.id === 'highlight' && this.highlight) || (b.id === 'finish' && this.pending === 'finish') ? { ...b, active: true } : b)),
          hunger: s.foodOn ? { frac: (s.hunger[first.id]?.left ?? 0) / hungerTicks(s), level: hungerLevel(s, first.id) } : undefined,
          meal: s.foodOn && (s.hunger[first.id]?.meal ?? false),
        }
      : null;
    this.registry.set('m_bar', bar);
    this.squad.publish();
    this.registry.set('b_sel', lines.length ? lines.join('\n') : 'Nobody selected');

    const hint =
      this.pending === 'hold' ? 'Click where to hold (right-click cancels)'
      : this.pending === 'bond' ? `Click to mark up to 3 zombies for the bond move${this.kind.bondNote} (right-click cancels)`
      : this.pending === 'finish' ? 'Click a fallen raider who is about to turn (right-click cancels)'
      : this.pending === 'build' ? `Click a tile to build a barricade, ${base.barricade.cost} scrap each (right-click cancels)`
      : this.pending === 'fix' ? `Click a broken window or door: ${base.fix.time} s of work and ${base.fix.cost} scrap (right-click cancels)`
      : this.pending === 'spike' || this.pending === 'can' ? `Click a tile for a ${TRAP_NAME[this.pending]}, ${this.trapPrice(this.pending)}; click a spent pit to re-arm it; T switches type (right-click cancels)`
      : '';
    this.registry.set('b_hint', this.time.now < this.toastUntil ? this.toastText : this.build?.hint() || hint);
    this.registry.set('b_objective', s.status === 'success' ? '' : this.kind.objective(s));
    let banner = '';
    if (s.status === 'failed') banner = this.kind.failBanner(s, this.retryable(), this.heldWave());
    else if (this.paused) banner = 'PAUSED  (Space to resume; no orders while paused)';
    this.registry.set('b_banner', banner);
  }


  /** Story moments from the sim, one per frame and never over an open dialogue: warning, arrival, win. */
  private storyEvents(): void {
    const s = this.state;
    if (this.eventsSeen >= s.events.length || this.scene.isActive(DIALOGUE_SCENE)) return;
    const e = s.events[this.eventsSeen++]!;
    if (isBase2(s)) return this.waveEvent(s, e.kind);
    if (isHut(s)) return this.hutEvent(s, e.kind);
    if (e.kind === 'herdWarning') openDialogue(this, story.dialogue.herdWarning[s.herd.from] as DialogueLine[]); // the line names the edge (DESIGN §12)
    else if (e.kind === 'herdArrives') {
      const [px, py] = edgePoint(s.herd.from, this.n, base.herd.inset + 3);
      this.feel.herdArrives(px, py); // flash and pan to the herd's edge (DESIGN §19)
      this.toastText = 'The herd is here!';
      this.toastUntil = this.time.now + BARK_MS;
    } else {
      this.saveWin();
      const result = baseResult(this.state);
      const filed = recordRun(browserStorage(), result, this.state.difficulty); // filed at once, like Mission 1 (DESIGN §21)
      // the win talk, the debrief, then why they go (DESIGN §25) and on to Mission 2
      openDialogue(this, story.dialogue.base1Win as DialogueLine[], () =>
        openDebrief(this, result, filed, () => openDialogue(this, story.dialogue.base1Why as DialogueLine[], () => this.moveOn('Mission', { mission: 'm02' }, 'Mission2'))),
      );
    }
  }

  /** The hut's wave night (DESIGN §28): its direction told, the herd arriving, the herd beaten (stand-in wording until H13). */
  private hutEvent(s: HutState, kind: BaseState['events'][number]['kind']): void {
    if (kind === 'hutEnd') return this.moveOn('Menu', {}, 'ToBeContinued'); // the dawn after night 23 (DESIGN §28 *Build order*)
    // stand-in lines (H16, H17), for the user's approval
    const said: Partial<Record<typeof kind, string>> = {
      turned: 'Someone hid a bite. They have turned inside the camp!',
      newcomer: 'A newcomer came through the open gate.',
      risen: 'A Bitten body has risen in the camp!',
    };
    if (kind === 'raidArrives' || kind === 'raidOver') {
      const raid = s.defense.raid;
      if (kind === 'raidArrives' && raid) {
        const [px, py] = edgePoint(raid.from, this.n, 14);
        this.feel.herdArrives(px, py);
      }
      this.toastText = raidNote(s, kind); // stand-in lines (H20), for the user's approval
      this.toastUntil = this.time.now + BARK_MS;
      return;
    }
    const line = said[kind];
    if (line) {
      this.toastText = line;
      this.toastUntil = this.time.now + BARK_MS;
      return;
    }
    const w = s.defense.wave;
    if (!w) return;
    if (kind === 'herdWarning') this.toastText = `A herd comes from the ${w.from} tonight. Put guards on the walls.`;
    else if (kind === 'herdArrives') {
      const [px, py] = edgePoint(w.from, this.n, 14);
      this.feel.herdArrives(px, py);
      this.toastText = 'The herd is here!';
    } else if (kind === 'waveBeaten') this.toastText = `Night ${w.night}: the herd is beaten.`;
    else return;
    this.toastUntil = this.time.now + BARK_MS;
  }

  /** Base 2's moments (DESIGN §25): a wave arrives or is beaten; after the third, the talk about leaving and the debrief. */
  private waveEvent(s: Base2State, kind: BaseState['events'][number]['kind']): void {
    if (kind === 'waveArrives') {
      const [px, py] = edgePoint(s.waves.sides[s.waves.n]!, this.n, 8);
      this.feel.herdArrives(px, py);
      this.toastText = `Wave ${s.waves.n + 1} is here!`;
      this.toastUntil = this.time.now + BARK_MS;
    } else if (kind === 'waveBeaten') {
      this.toastText = `Wave ${s.waves.n} beaten. Repair and set traps.`;
      this.toastUntil = this.time.now + BARK_MS;
    } else {
      this.saveWin();
      const result = baseResult(this.state);
      const filed = recordRun(browserStorage(), result, this.state.difficulty); // filed at once, as in Base 1 (DESIGN §21)
      // the talk about leaving, the debrief, then Ray's hut card and the hut itself (DESIGN §25, §28)
      openDialogue(this, story.dialogue.base2Leave as DialogueLine[], () => openDebrief(this, result, filed, () => this.moveOn('Base', { hut: true } satisfies BaseData, 'Hut')));
    }
  }

  /**
   * The base is won, saved at once (DESIGN §18): Base 1 saves Mission 2 with the ammo, scrap and food left; Base 2 saves
   * the hut with the scrap and ammo left (DESIGN §28).
   */
  private saveWin(): void {
    const from = this.campaign();
    if (!from) return; // e.g. a debug start with no campaign: nothing to save
    const s = this.state;
    const next = this.kind.won(from, s);
    this.registry.set('campaign', next);
    saveCampaign(browserStorage(), next);
  }

  /** On to the next scene once the closing lines and the debrief are over. */
  private moveOn(key: string, data: object, card: string): void {
    if (this.won) return; // once
    this.won = true;
    delete (window as unknown as { dw?: unknown }).dw;
    changeScene(this, key, data, card);
  }

  /** New barks from the sim ("I need to eat something.") show as a message for a few seconds. */
  private barks(): void {
    for (; this.saidSeen < this.state.said.length; this.saidSeen++) {
      const m = this.state.said[this.saidSeen]!;
      const who = this.state.survivors.find((u) => u.id === m.id);
      this.toastText = `${who ? name(who) : m.id}: "${m.text}"`;
      this.toastUntil = this.time.now + BARK_MS;
    }
  }

  update(_t: number, dt: number): void {
    this.view.update(dt);
    this.seeThrough(dt);
    const p = this.input.activePointer;

    if (isHut(this.state)) this.state.difficulty = options().difficulty; // the hut takes a new level at once (DESIGN §28)
    const running = this.state.status === 'playing' && !this.paused;
    if (running) {
      const f = frameTicks(this.acc, dt, this.speed);
      for (let i = 0; i < f.ticks; i++) this.tickOnce();
      this.acc = f.acc;
    } else this.acc = 0;
    const frac = running ? this.acc / STEP_MS : 1;
    this.easeSpread(frac, dt);
    this.sync(frac);
    this.bow.sync(this.state, (u) => this.drawnAt(u, frac));
    followBond(this.view, this.state, this.n);
    if (this.kind.clock && snowLies(this.state.tick) !== this.snowy) this.bakeWorldGround(!this.snowy); // the first snow, or a retry back before it
    const rain = !this.kind.weather ? 0 : rainLevel(this.state.tick, HERD_WARN_TICK, HERD_ARRIVE_TICK, this.state.herd.spawned, herdCount(this.state));
    this.feel.frame(this.state, rain);
    const sw = tileToWorld(this.state.stove.x, this.state.stove.y, this.n);
    const dusk = this.kind.clock ? darkness(this.state.tick) : this.kind.weather ? duskLevel(this.state.tick, HERD_WARN_TICK, HERD_ARRIVE_TICK) : 0;
    publishAtmos(this, this.view, { dusk, rain, fog: 0, lights: this.state.foodOn ? [{ x: sw.x, y: sw.y - 8, r: STOVE_GLOW, phase: 0 }] : [] });
    this.scaleLabels();
    this.drawFx(frac);
    this.barks();
    this.storyEvents();
    this.showIncident();

    if (this.state.status === 'failed') {
      this.endedAt += dt;
      if (this.endedAt >= RESTART_MS && !this.retryable()) this.again();
    }


    const t = this.tileOf(p);
    const inside = t.x >= 0 && t.y >= 0 && t.x < this.n && t.y < this.n && !this.onBar(p);
    this.build?.hover(t, inside);
    this.hover.setVisible(inside).setTint(this.pending ? 0xe8c46a : 0xffffff);
    const under = this.onBar(p) ? null : this.targetAt(this.worldOf(p));
    const finishing = under !== null && this.pending === 'finish' && this.canOrder;
    this.view.setCursor(finishing ? finishCursor(this.riserAt(this.worldOf(p)) !== null) : under ? cursorFor(resolveClick(under.kind, this.canOrder && this.chosen().length > 0), this.pending !== null && this.canOrder) : 'default');
    this.outline.set(under?.kind === 'object' && under.id ? (under.id === 'stove' ? this.stoveSprite : (this.openSprites.get(under.id) ?? null)) : null);
    if (inside) {
      const w = tileToWorld(t.x, t.y, this.n);
      this.hover.setPosition(w.x, w.y);
    }
    this.publish();
  }
}

/** Screen overlay over a base: resources, hunger, selection, hints, the Help button and the pause / fail banner. */
export class BaseHudScene extends Phaser.Scene {
  private counters!: CounterRow;
  private hungerIcon!: Phaser.GameObjects.Image;
  private hunger!: Phaser.GameObjects.Text;
  private objective!: Phaser.GameObjects.Text;
  private sel!: Phaser.GameObjects.Text;
  private hint!: Phaser.GameObjects.Text;
  private banner!: Phaser.GameObjects.Text;
  private help!: HelpButton;

  constructor() {
    super('BaseHud');
  }

  create(): void {
    const { width, height } = this.scale;
    const box = { backgroundColor: '#1d201cb0', padding: { x: 10, y: 6 } };
    this.counters = new CounterRow(this, FONT);
    // Z101: padded boxes start hidden; `update` shows each once it has text (an empty one is a dark rectangle while a dialogue pauses this HUD before its first update).
    this.hungerIcon = uiImage(this, 'icon_hud_hunger', 16, 52, 24).setVisible(false);
    this.hunger = this.add.text(16, 52, '', { fontFamily: FONT, fontSize: '16px', color: '#a8a69e', ...box }).setVisible(false);
    this.objective = this.add.text(16, 88, '', { fontFamily: FONT, fontSize: '18px', color: '#f0dc8a', ...box }).setVisible(false);
    this.sel = this.add.text(16, height - barH() - 12, '', { fontFamily: FONT, fontSize: '18px', color: '#e8e6de', ...box }).setOrigin(0, 1).setVisible(false);
    this.hint = this.add.text(width / 2, height - barH() - 12, '', { fontFamily: FONT, fontSize: '20px', color: '#f0dc8a', wordWrap: { width: HINT_WRAP }, align: 'center', ...box }).setOrigin(0.5, 1).setVisible(false);
    this.banner = this.add.text(width / 2, height * 0.35, '', { fontFamily: FONT, fontSize: '34px', color: '#ffffff', backgroundColor: '#141614d0', padding: { x: 24, y: 14 }, align: 'center' }).setOrigin(0.5).setVisible(false);
    this.help = new HelpButton(this);
  }

  /** Text size (DESIGN §19): sizes and rows follow the option each frame, so a change in the pause menu applies at once. */
  private layout(): void {
    this.help.layout();
    const { height } = this.scale;
    scaleText(this.hunger, 16, 10, 6);
    scaleText(this.objective, 18, 10, 6);
    scaleText(this.sel, 18, 10, 6);
    scaleText(this.hint, 20, 10, 6);
    scaleText(this.banner, 34, 24, 14);
    sizeBanner(this.banner, this.scale.width);
    const icon = ui(24); // the hunger line starts after its icon (DESIGN §19 UI art)
    this.hungerIcon.setDisplaySize(icon, icon).setPosition(16, ui(52) + Math.round((this.hunger.height - icon) / 2));
    placeText(this.hunger, 16 + icon + 4, 52);
    placeText(this.objective, 16, this.hunger.text === '' ? 52 : 88); // moves up when there is no hunger line
    this.sel.setPosition(16, height - barH() - 12);
  }

  update(): void {
    this.layout();
    const r = this.registry;
    // clear of the Help button at the top right
    this.counters.update((r.get('b_counters') as Counter[] | undefined) ?? [], 16, 12, this.scale.width - 16 - ui(44) - 8);
    const hunger = (r.get('b_hunger') as string | undefined) ?? '';
    this.hunger.setText(hunger).setColor((r.get('b_hunger_color') as string | undefined) ?? '#a8a69e').setVisible(hunger !== '');
    this.hungerIcon.setVisible(hunger !== '');
    const objective = (r.get('b_objective') as string | undefined) ?? '';
    this.objective.setText(objective).setVisible(objective !== '');
    this.objective.y = Math.max(this.objective.y, this.counters.bottom + 2); // the hut's top bar wraps at large text
    const sel = (r.get('b_sel') as string | undefined) ?? '';
    this.sel.setText(sel).setVisible(sel !== '');
    const hint = (r.get('b_hint') as string | undefined) ?? '';
    this.hint.setText(fillHelp(hint)).setVisible(hint !== '');
    // five cards at large text reach the selection lines and the hint: both step to their right
    this.sel.setX(clearOfSquad(r, this.sel.y - this.sel.height));
    placeHint(this.hint, this.sel, this.scale.width);
    const left = clearOfSquad(r, this.hint.y - this.hint.height);
    this.hint.setX(Math.max(this.hint.x, left + this.hint.width / 2));
    const banner = (r.get('b_banner') as string | undefined) ?? '';
    this.banner.setText(banner).setVisible(banner !== '');
  }
}
