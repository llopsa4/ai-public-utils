// GP7: writes godot/tests/traces/run.json, the full-run scenario. It plays seed 1 in the TypeScript sim with a fixed script
// (decisions taken from the state every few ticks) and records every order it gives with its tick, so the trace replays the
// same game from the order list alone. Not a balance tool: it only has to reach the result after wave 8 while using builds,
// upgrades, a draft, riders, a barricade line and each power.
//
//   node --import tsx scripts/parity/make-run.ts            writes the scenario and prints a summary
//
// The camp starts as newGame(1) plus a grant of gift and goods (`setup`): the daily gift (at most 2 a day, about 48 by wave 8) cannot
// buy the ~126 the whole upgrade tree costs.
import { writeFileSync } from 'node:fs';
import { liveAnimals } from '../../src/sim/animals';
import { buildingDefs, placementError } from '../../src/sim/buildings';
import { campCentre } from '../../src/sim/map';
import { canWork } from '../../src/sim/people';
import { castError, hasUpgrade, missingFor, upgradeNeeds, type UpgradeId } from '../../src/sim/upgrades';
import type { Order, Person, Tile2 } from '../../src/sim/state';
import { queueOrders, step } from '../../src/sim/tick';
import { newFightGame, type Setup } from './fight';
import { unityBand } from '../../src/sim/economy';

const SEED = 1;
const SETUP: Setup = { gift: 130, store: { food: 600, wood: 400, hides: 80 } };
const OUT = 'godot/tests/traces/run.json';
const MAX_TICKS = 31000;

const s = newFightGame(SEED, SETUP);
const log: { tick: number; orders: Order[] }[] = [];
function give(...orders: Order[]): void {
  if (orders.length === 0) return;
  const last = log[log.length - 1];
  if (last && last.tick === s.tick) last.orders.push(...orders);
  else log.push({ tick: s.tick, orders });
  queueOrders(s, structuredClone(orders));
}

const [cx, cy] = campCentre(s.map);
const n = s.map.size;
const adults = () => s.people.filter((p) => p.age === 'adult');
const byId = (id: number) => s.people.find((p) => p.id === id);

/** Nearest tiles of a kind to the camp centre, for chop and gather orders. */
function nearestTiles(kind: string, count: number, minAmount = 1): Tile2[] {
  const out: { t: Tile2; d: number }[] = [];
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const i = y * n + x;
    if (s.map.tiles[i] === kind && s.map.amount[i] >= minAmount) out.push({ t: [x, y], d: Math.hypot(x - cx, y - cy) });
  }
  return out.sort((a, b) => a.d - b.d).slice(0, count).map((e) => e.t);
}

/** The first spot (rings out from the fire) where a building can go, keeping a free tile round it. */
function spotFor(type: string, near: Tile2 = [cx, cy]): Tile2 | null {
  const [w, h] = (buildingDefs[type] as { size?: Tile2 }).size ?? [2, 2];
  for (let r = 3; r <= 14; r++) {
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue;
      const x = near[0] + dx, y = near[1] + dy;
      if (placementError(s, type, x, y)) continue;
      // Keep a one-tile gap to other buildings so walkways stay open.
      let clear = true;
      for (let yy = y - 1; yy <= y + h && clear; yy++) for (let xx = x - 1; xx <= x + w && clear; xx++) {
        if (xx < 0 || yy < 0 || xx >= n || yy >= n || s.blocked[yy * n + xx]) clear = false;
      }
      if (clear) return [x, y];
    }
  }
  return null;
}

const siteCount = () => s.buildings.filter((b) => !b.done).length;

/** Places a building with up to 3 free adults as builders. */
function place(type: string, near?: Tile2): boolean {
  const at = spotFor(type, near);
  if (!at) return false;
  // Builders named on a site wait there for haulers; the free adults haul and then build by themselves, so a plain
  // site gets none (the barricade line names two).
  give({ type: 'place', building: type, at });
  return true;
}

function buy(id: UpgradeId): boolean {
  if (hasUpgrade(s, id) || upgradeNeeds(s, id) || missingFor(s, id).length > 0) return false;
  give({ type: 'buy', upgrade: id });
  return true;
}

// ---- the script ----

const BUILD_ORDER: string[] = [
  'tipi', 'tipi', 'hunting_lodge', 'gathering_spot', 'drying_rack', 'healers_lodge', 'tipi',
  'scouts_lodge', 'lancers_lodge', 'archers_lodge', 'horse_corral', 'spirit_lodge', 'trap', 'trap', 'fire_pit', 'fire_pit',
];
const BUY_ORDER: UpgradeId[] = [
  'dogs', 'bows', 'healers', 'tools', 'scouts', 'warriors', 'builders', 'barricades', 'horses', 'riders', 'spirits',
  'spirit_warriors', 'guardian_wolves', 'bison_charge', 'storm_caller',
];
let buildIdx = 0;
let barricadeLine = false;
/** Four adults kept free: never given other work, so idle they haul to sites and build them by themselves. */
const BUILDERS = new Set(adults().slice(-4).map((p) => p.id));
/** People given to lodges and societies (and the builders), so the work loop leaves them alone. */
const kept = new Set<number>(BUILDERS);
/** The tick each person was last given work, so an order still in the queue is not given twice. */
const told = new Map<number, number>();
const fighters = new Set<number>();

function staff(type: string, want: number): void {
  const b = s.buildings.find((x) => x.type === type && x.done);
  if (!b) return;
  const have = s.people.filter((p) => p.job?.building === b.id).length;
  if (have >= want) return;
  const pick = adults().filter((p) => !kept.has(p.id) && !p.drafted).slice(0, want - have);
  if (pick.length === 0) return;
  for (const p of pick) {
    kept.add(p.id);
    told.set(p.id, s.tick);
  }
  if (type === 'lancers_lodge' || type === 'archers_lodge') for (const p of pick) fighters.add(p.id);
  give({ type: 'assign', ids: pick.map((p) => p.id), building: b.id });
}

/** Sends idle, unkept adults to chop or gather, by what the store lacks. */
function work(): void {
  const ready = (p: Person) => !BUILDERS.has(p.id) && !p.drafted && p.job === null && s.tick - (told.get(p.id) ?? -1e9) > 100;
  const idle = adults().filter(ready);
  const elders = s.people.filter((p) => p.age === 'elder' && ready(p));
  const berry0 = nearestTiles('berry', 8, 5);
  elders.forEach((p, i) => {
    if (!berry0.length) return;
    told.set(p.id, s.tick);
    give({ type: 'assign', ids: [p.id], job: 'gather', tile: berry0[i % berry0.length] });
  });
  if (idle.length === 0) return;
  for (const p of idle) told.set(p.id, s.tick);
  if (idle.length === 0) return;
  const woodLow = s.store.wood < 150;
  const foodLow = s.store.food < 200;
  const choppers = idle.filter((_, i) => (woodLow && !foodLow) || (woodLow && i % 2 === 0) || (!woodLow && !foodLow && i % 2 === 0));
  const gatherers = idle.filter((p) => !choppers.includes(p));
  const forest = nearestTiles('forest', 6, 5);
  const berry = nearestTiles('berry', 6, 5);
  choppers.forEach((p, i) => forest.length && canWork(p, 'chop') && give({ type: 'assign', ids: [p.id], job: 'chop', tile: forest[i % forest.length] }));
  gatherers.forEach((p, i) => berry.length && give({ type: 'assign', ids: [p.id], job: 'gather', tile: berry[i % berry.length] }));
}

let lastWave = -1;
let draftedForWave = -1;
const castThisWave = new Set<string>();
/** The tick a power first fires in each wave, staggered so allies, the bison and the storm meet the pack. */
function wavePlay(): void {
  const wi = s.waves.findIndex((w) => w.phase === 'warning' || w.phase === 'active');
  if (wi < 0) {
    if (draftedForWave >= 0 && s.enemies.length === 0) {
      const ids = s.people.filter((p) => p.drafted).map((p) => p.id);
      if (ids.length) give({ type: 'draft', ids, on: false });
      draftedForWave = -1;
    }
    return;
  }
  if (wi !== lastWave) {
    lastWave = wi;
    castThisWave.clear();
  }
  if (draftedForWave !== wi) {
    draftedForWave = wi;
    // Every adult but the builders and healers takes up arms; they go back to their work after the wave.
    const ids = adults().filter((p) => !BUILDERS.has(p.id) && p.job?.kind !== 'heal').map((p) => p.id);
    if (ids.length) {
      give({ type: 'draft', ids, on: true });
      give({ type: 'move', ids, to: [cx, cy - 3] });
      give({ type: 'stance', ids, stance: wi % 2 ? 'chase' : 'defend' });
    }
  }
  if (s.enemies.length === 0) return;
  // Attack order on the nearest wolf for the archers once it is close.
  const near = s.enemies
    .map((e) => ({ e, d: Math.hypot(e.x - cx, e.y - cy) }))
    .sort((a, b) => a.d - b.d)[0];
  if (near && near.d < 18 && s.tick % 100 === 0) {
    const archers = [...fighters].filter((id) => byId(id)?.society === 'archers' && byId(id)?.drafted);
    if (archers.length) give({ type: 'attack', ids: archers, enemy: near.e.id });
  }
  if (!near || near.d > 16) return;
  const mid: Tile2 = [
    Math.round(s.enemies.reduce((a, e) => a + e.x, 0) / s.enemies.length),
    Math.round(s.enemies.reduce((a, e) => a + e.y, 0) / s.enemies.length),
  ];
  for (const power of ['storm_caller', 'bison_charge', 'spirit_warriors', 'guardian_wolves'] as const) {
    if (castThisWave.has(power) || !hasUpgrade(s, power)) continue;
    const at = power === 'storm_caller' || power === 'bison_charge' ? mid : undefined;
    if (castError(s, power, at)) continue;
    castThisWave.add(power);
    give(at ? { type: 'cast', power, at } : { type: 'cast', power });
    break; // one a tick, the next when this check runs again
  }
}

// Opening: hunters on the nearest deer, everybody else to work.
{
  const deer = liveAnimals(s).sort((a, b) => Math.hypot(a.x - cx, a.y - cy) - Math.hypot(b.x - cx, b.y - cy))[0];
  const hunters = adults().slice(0, 2).map((p) => p.id);
  for (const id of hunters) told.set(id, 0);
  if (deer) give({ type: 'hunt', ids: hunters, animal: deer.id });
  give({ type: 'speed', value: 2 }, { type: 'pause', on: false });
  work();
}

const cover = { stormWolfTicks: 0, bisonHits: 0, allies: 0, mounted: 0 };
while (s.result === null && s.tick < MAX_TICKS) {
  if (s.tick % 20 === 0) {
    wavePlay();
    const fighting = s.enemies.length > 0;
    if (!fighting) {
      for (const id of BUY_ORDER) if (buy(id)) break;
      if (buildIdx < BUILD_ORDER.length && siteCount() < 2) {
        const type = BUILD_ORDER[buildIdx];
        const def = buildingDefs[type];
        if (def.requires && !s.upgrades.includes(def.requires)) {
          // Wait for its upgrade.
        } else if (type === 'trap' || type === 'fire_pit') {
          const at = spotFor(type, [cx, cy - 9]);
          if (at && !placementError(s, type, at[0], at[1])) {
            give({ type: 'place', building: type, at });
            buildIdx++;
          }
        } else if (place(type)) buildIdx++;
      }
      if (!barricadeLine && hasUpgrade(s, 'barricades') && s.store.wood >= 40 && siteCount() < 2) {
        // A line of 6 north-east of the camp (diagonal), dragged in one go.
        const a: Tile2 = [cx + 6, cy - 10];
        const line: Tile2[] = [1, 2, 3, 4, 5].map((k) => [a[0] + k, a[1] + k]);
        const builders = [...BUILDERS].filter((id) => byId(id)).slice(0, 2);
        give({ type: 'place', building: 'barricade', at: a, line, builders });
        barricadeLine = true;
      }
      staff('hunting_lodge', 2);
      staff('lancers_lodge', 3);
      staff('archers_lodge', 2);
      staff('scouts_lodge', 1);
      staff('healers_lodge', 1);
      staff('horse_corral', 1);
      staff('gathering_spot', 2);
      staff('drying_rack', 1);
      work();
    }
  }
  for (const e of s.effects ?? []) {
    const near = s.enemies.filter((w) => Math.hypot(w.x - e.x, w.y - e.y) <= 5).length;
    if (e.kind === 'storm' && near) cover.stormWolfTicks++;
    if (e.kind === 'bison') cover.bisonHits = Math.max(cover.bisonHits, e.hit.length);
  }
  cover.allies = Math.max(cover.allies, (s.allies ?? []).length);
  cover.mounted = Math.max(cover.mounted, s.people.filter((p) => p.mounted).length);
  if (process.env.VERBOSE && s.tick % 1200 === 0) {
    console.log(`t${s.tick} people ${s.people.length} wot ${s.wotakuye.toFixed(0)} gift ${s.gift} store ${Object.values(s.store).map((v) => v.toFixed(0)).join('/')} build ${buildIdx} up ${s.upgrades.length} enemies ${s.enemies.length} drafted ${s.people.filter((p) => p.drafted).length} mounted ${s.people.filter((p) => p.mounted).length} jobs ${JSON.stringify(s.people.reduce((m, p) => ((m[p.job?.kind ?? '-'] = (m[p.job?.kind ?? '-'] ?? 0) + 1), m), {} as Record<string, number>))}`);
  }
  step(s, 1);
}

const scenario = { mode: 'work', seed: SEED, ticks: s.tick, setup: SETUP, orders: log };
writeFileSync(OUT, JSON.stringify(scenario, null, 1) + '\n');
const ordersByType: Record<string, number> = {};
for (const l of log) for (const o of l.orders) ordersByType[o.type] = (ordersByType[o.type] ?? 0) + 1;
console.log(`result ${s.result} at tick ${s.tick}, people ${s.people.length}, band ${unityBand(s).name}, gift ${s.gift}`);
console.log(`upgrades ${s.upgrades.join(' ')}`);
console.log(`buildings ${s.buildings.filter((b) => b.done).map((b) => b.type).join(' ')}`);
console.log(`waves ${s.waves.map((w) => w.phase).join(' ')}; horses ${s.horses}; covered ${JSON.stringify(cover)}`);
console.log(`orders ${JSON.stringify(ordersByType)}`);
console.log(`store ${JSON.stringify(s.store)}; buildIdx ${buildIdx}/${BUILD_ORDER.length}`);
