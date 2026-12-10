// A fight-only run for scene traces (GP5): the part of `tick.ts` that GP5 ports (people who fight or flee, wild game, allies,
// effects, wolves, the economy, waves) without jobs and orders beyond draft / stance / attack (GP6 ports them), so a wave trace
// can be compared tick by tick before the full tick exists. People never take work: undrafted people stand still until wolves
// come, then flee to the fire. `godot/tests/Trace*.cs` runs the same loop; GP7's full tick supersedes this (the `mode` of
// `fight` scenarios stays as an extra check).
import jobsData from '../../src/data/jobs.json';
import { stepAllies } from '../../src/sim/allies';
import { spawnStartHerds, stepAnimals } from '../../src/sim/animals';
import { stepEnemies, stepFighter, stepFlee } from '../../src/sim/combat';
import { stepEconomy } from '../../src/sim/economy';
import { stepEffects } from '../../src/sim/effects';
import { flushOrders } from '../../src/sim/orders';
import { assignHousing, idleTask, movePerson, spawnPeople } from '../../src/sim/people';
import { addBuilding, createState, type GameState } from '../../src/sim/state';
import { stepWaves } from '../../src/sim/waves';

/** What a scenario changes in the new camp before tick 0 (applied in this order). */
export interface Setup {
  /** Extra finished buildings; a person's `job.building` is an index into this list. */
  buildings?: { type: string; x: number; y: number }[];
  upgrades?: string[];
  /** Societies by person id (the lodges that normally give them). */
  society?: { ids: number[]; society: string }[];
  /** Places a person (and gives them a job) before the run starts. */
  people?: { id: number; x: number; y: number; job?: { kind: string; building: number } }[];
  horses?: number;
  /** Sets these store amounts (nobody works in a fight run, so the store would run dry). */
  store?: Record<string, number>;
  /** Sets the gift value (GP7's full run: a camp cannot earn every upgrade by wave 8). */
  gift?: number;
}

export function newFightGame(seed: number, setup: Setup = {}): GameState {
  const s = createState(seed);
  spawnPeople(s);
  assignHousing(s);
  spawnStartHerds(s);
  const added = (setup.buildings ?? []).map((b) => addBuilding(s, b.type, b.x, b.y, true));
  s.upgrades.push(...(setup.upgrades ?? []));
  s.horses = setup.horses ?? 0;
  Object.assign(s.store, setup.store ?? {});
  if (setup.gift !== undefined) s.gift = setup.gift;
  for (const g of setup.society ?? []) for (const id of g.ids) s.people.find((p) => p.id === id)!.society = g.society;
  for (const q of setup.people ?? []) {
    const p = s.people.find((x) => x.id === q.id)!;
    p.x = q.x;
    p.y = q.y;
    if (q.job) p.job = { kind: q.job.kind as never, building: added[q.job.building].id, tile: null };
  }
  return s;
}

const RETRY = jobsData.storeRetryTicks;

function stepPersonFight(s: GameState, p: GameState['people'][number]): void {
  if (p.cooldown > 0) p.cooldown--;
  if (p.drafted) {
    if (stepFighter(s, p) || p.task.step !== 'walk') return;
  } else if (s.enemies.length > 0 || p.task.step === 'flee') {
    if (stepFlee(s, p)) return;
  }
  if (p.task.step !== 'walk') return;
  const r = movePerson(s, p);
  if (r === 'moving') return;
  p.task = idleTask(r === 'blocked' ? RETRY : 0);
}

export function fightStep(s: GameState): void {
  if (s.result !== null) return;
  flushOrders(s);
  for (const p of s.people) stepPersonFight(s, p);
  stepAnimals(s);
  stepAllies(s);
  stepEffects(s);
  stepEnemies(s);
  s.tick++;
  stepEconomy(s);
  stepWaves(s);
}
