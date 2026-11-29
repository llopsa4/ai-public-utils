// Z94: Base 2 (DESIGN §25): three raider waves from different sides, repair gaps, drawn zombies, wave checkpoints.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import data from '../src/data/base2.json';
import { addRaider, addZombie, baseButtons, orderFix, placeBarricade, stepBase } from '../src/sim/base';
import { type Base2State, WAVE_COUNT, base2FailText, checkpointOf2, createBase2, raidersLeft, restoreBase2, rollSides, stepBase2, waveObjective, waveSize, waveWarned } from '../src/sim/base2';
import { damage } from '../src/sim/combat';
import { FLOOR, getTile, isBlocked } from '../src/sim/grid';
import { highlightAvailable } from '../src/sim/highlight';
import { findPath } from '../src/sim/path';
import { TICK_HZ } from '../src/sim/time';

const run = (s: Base2State, ticks: number): void => {
  for (let i = 0; i < ticks; i++) stepBase2(s);
};
/** The wave rules without the fight: survivors cannot be hurt. */
const shield = (s: Base2State): void => {
  for (const u of s.survivors) u.hp = u.maxHp = 1e9;
};
const raiders = (s: Base2State) => s.enemies.filter((e) => e.kind === 'human' && e.hp > 0);
const zombies = (s: Base2State) => s.enemies.filter((e) => e.kind === 'zombie' && e.hp > 0);
const killRaiders = (s: Base2State): void => {
  for (const e of raiders(s)) damage(s, e, e.hp);
};
/** Runs to the wave's arrival. */
const arrive = (s: Base2State): void => run(s, s.waves.at - s.tick);

test('the estate: five survivors, nine broken openings, the fence broken, no food, no zombies, Theo highlight', () => {
  const s = createBase2();
  assert.equal(s.grid.size, 80);
  assert.deepEqual(s.survivors.map((u) => u.kind), ['fighter', 'scout', 'hunter', 'archer', 'tinkerer']);
  assert.ok(s.survivors[0]!.weapons.includes('pistol'), 'Cass has her pistol');
  assert.equal(s.enemies.length, 0);
  assert.equal(s.openings.length, 9);
  for (const o of s.openings) assert.equal(getTile(s.grid, o.x, o.y), FLOOR, `${o.id} is a gap`);
  for (const [x, y] of [...data.breaches, ...data.opened]) assert.equal(getTile(s.grid, x!, y!), FLOOR);
  for (const u of s.survivors) assert.ok(!isBlocked(s.grid, u.x, u.y), `${u.id} stands on a free tile`);
  assert.equal(s.foodOn, false);
  assert.deepEqual([s.ammo, s.scrap], [data.start.ammo, data.start.scrap]);
  assert.ok(highlightAvailable(s));
  const ids = baseButtons(s, s.survivors[0]!).map((b) => b.id);
  assert.ok(ids.includes('fix') && ids.includes('build') && !ids.includes('eat') && !ids.includes('cook'));
});

test('carried over: the stock and the start tiles', () => {
  const s = createBase2({ ammo: 20, scrap: 9, start: [{ id: 'tinkerer', x: 45, y: 29, facing: [1, 0] }] });
  assert.deepEqual([s.ammo, s.scrap], [20, 9]);
  const theo = s.survivors[4]!;
  assert.deepEqual([theo.x, theo.y, theo.facing], [45, 29, [1, 0]]);
});

test('three waves come from three different sides, each larger than the last on every difficulty', () => {
  for (let i = 0; i < 20; i++) assert.equal(new Set(rollSides(() => ((i * 7 + 3) % 20) / 20)).size, WAVE_COUNT);
  assert.equal(new Set(rollSides()).size, 3);
  for (const difficulty of ['easy', 'normal', 'hard'] as const) {
    const sizes = [0, 1, 2].map((n) => waveSize({ difficulty }, n));
    assert.ok(sizes[0]! < sizes[1]! && sizes[1]! < sizes[2]!, `${difficulty}: ${sizes}`);
  }
});

test('every side spawns the whole of the biggest wave on free tiles that lead into the estate', () => {
  for (const side of ['north', 'east', 'south', 'west'] as const) {
    const s = createBase2({ difficulty: 'hard' });
    shield(s);
    s.waves.sides = [side, side, side];
    s.waves.n = 2;
    arrive(s);
    const list = raiders(s);
    assert.equal(list.length, waveSize(s, 2), side);
    for (const e of list) {
      assert.ok(findPath(s.grid, [Math.round(e.x), Math.round(e.y)], [36, 36]), `${side}: ${e.id} can reach the house`);
      const near = side === 'north' ? e.y : side === 'south' ? 79 - e.y : side === 'west' ? e.x : 79 - e.x;
      assert.ok(near < 12, `${side}: ${e.id} entered at its edge (${e.x}, ${e.y})`);
    }
  }
});

test('no two raiders of a wave arrive on one tile: at least 1 tile apart', () => {
  for (const side of ['north', 'east', 'south', 'west'] as const) {
    for (const difficulty of ['easy', 'normal', 'hard'] as const) {
      for (let n = 0; n < WAVE_COUNT; n++) {
        const s = createBase2({ difficulty, sides: [side, side, side] });
        shield(s);
        s.waves.n = n;
        arrive(s);
        const list = raiders(s);
        assert.equal(list.length, waveSize(s, n));
        list.forEach((a, i) => {
          for (const b of list.slice(i + 1)) assert.ok(Math.hypot(a.x - b.x, a.y - b.y) >= 1, `${side} ${difficulty} wave ${n + 1}: ${a.id} and ${b.id}`);
        });
      }
    }
  }
});

test('the schedule: a repair gap, a warning, the wave, then a shorter gap, and a win after the third', () => {
  const s = createBase2();
  shield(s);
  assert.equal(waveObjective(s), 'Repair and set traps: wave 1 of 3 in 1:30');
  run(s, (data.waves.firstPrep - data.waves.warn) * TICK_HZ - 1);
  assert.ok(!waveWarned(s));
  run(s, 1);
  assert.ok(waveWarned(s));
  assert.equal(waveObjective(s), 'Wave 1 of 3 from the north in 0:20');
  arrive(s);
  assert.equal(s.waves.stage, 'fight');
  assert.equal(raidersLeft(s), 4);
  assert.deepEqual(s.events.map((e) => e.kind), ['waveArrives']);
  assert.equal(waveObjective(s), 'Wave 1 of 3: 4 raiders left');
  run(s, 10);
  assert.equal(raidersLeft(s), 4, 'it does not end while raiders stand');

  for (let n = 1; n < WAVE_COUNT; n++) {
    killRaiders(s);
    run(s, 1);
    assert.equal(s.waves.stage, 'prep');
    assert.equal(s.waves.n, n);
    assert.equal(s.waves.at - s.tick, data.waves.prep * TICK_HZ);
    assert.equal(s.events.at(-1)!.kind, 'waveBeaten');
    assert.equal(s.status, 'playing');
    arrive(s);
    assert.equal(raidersLeft(s), waveSize(s, n));
  }
  addZombie(s, 5, 5); // a zombie still walking does not hold back the win
  killRaiders(s);
  run(s, 1);
  assert.equal(s.status, 'success');
  assert.equal(s.events.at(-1)!.kind, 'win');
});

test("gunfire draws a few zombies once per wave, who walk to the shot", () => {
  const s = createBase2();
  shield(s);
  s.noises.push({ x: 38, y: 36, radius: 12, kind: 'shot', source: 'scout' } as never);
  run(s, 200);
  assert.equal(zombies(s).length, 0, 'nothing is drawn before the first wave');
  arrive(s);
  for (const e of raiders(s)) e.cooldown = 1e9; // only the shot made here
  s.noises = [{ x: 38, y: 20, radius: 12, kind: 'shot', source: 'scout' } as never];
  s.survivors[1]!.cooldown = 0;
  run(s, 1);
  assert.deepEqual(s.waves.zombiesTo, null, 'a noise from an earlier tick is not a new shot');
  shootOnce(s);
  assert.ok(s.waves.drawn);
  run(s, data.waves.zombieDelay * TICK_HZ);
  assert.equal(zombies(s).length, data.waves.zombies[0]);
  for (const z of zombies(s)) assert.ok(z.path.length > 0 || z.ai.mode !== 'wander', `${z.id} is on its way`);
  shootOnce(s);
  run(s, data.waves.zombieDelay * TICK_HZ);
  assert.equal(zombies(s).length, data.waves.zombies[0], 'only once per wave');
});

/** One survivor fires the pistol at a raider put beside them, so the tick makes a shot noise. */
function shootOnce(s: Base2State): void {
  const u = s.survivors[1]!;
  const id = addRaider(s, u.x, u.y + 1, [0, 1], `g9-${s.tick}`);
  const g = s.enemies.find((e) => e.id === id)!;
  g.cooldown = 1e9;
  u.cooldown = 0;
  u.order = { type: 'attack', target: id };
  run(s, 1);
  u.order = null;
  g.hp = 0;
  const keep = s.enemies.find((e) => e.kind === 'human' && e.hp > 0);
  assert.ok(keep, 'the wave is still on');
}

test('a raider with no survivor in view shoots a zombie in its sights', () => {
  const s = createBase2();
  shield(s);
  addRaider(s, 25, 50, [1, 0]);
  addZombie(s, 28, 50);
  const z = s.enemies[1]!;
  stepBase(s);
  assert.ok(z.hp < z.maxHp);
});

test('fixing and barricading work as in Base 1, and raiders are not let through', () => {
  const s = createBase2();
  assert.equal(placeBarricade(s, 40, 16), 'ok');
  assert.ok(isBlocked(s.grid, 40, 16));
  const u = s.survivors[0]!;
  assert.equal(orderFix(s, u.id, 'door1'), 'ok');
  run(s, 200);
  assert.ok(s.openings[0]!.fixed);
  assert.equal(s.scrap, data.start.scrap - 2);
});

test('a fence barricaded shut on every side keeps no wave out for good', () => {
  for (const side of ['north', 'east', 'south', 'west'] as const) {
    const s = createBase2({ sides: [side, side, side] });
    shield(s);
    for (const [x, y] of [...data.breaches, [38, 58], [39, 58], [40, 58], [41, 58]]) assert.equal(placeBarricade(s, x!, y!), 'ok');
    arrive(s);
    const inside = () => raiders(s).filter((e) => e.x > 18 && e.x < 62 && e.y > 16 && e.y < 58).length;
    for (let i = 0; i < 90 * TICK_HZ && inside() === 0; i++) stepBase2(s);
    assert.ok(inside() > 0, `${side}: raiders got in`);
    assert.ok(s.barricades.length < 10, `${side}: through a barricade`);
  }
});

test('a survivor dying fails the run, and the line names a raider', () => {
  const s = createBase2();
  damage(s, s.survivors[4]!, 999, 'human');
  run(s, 1);
  assert.equal(s.status, 'failed');
  assert.equal(base2FailText(s), 'Theo was shot by a raider.');
});

test('checkpoints: one per repair gap, none during a wave; a stored one restores and runs the wave again', () => {
  const s = createBase2({ sides: ['south', 'west', 'north'] });
  shield(s);
  const first = checkpointOf2(s)!;
  assert.equal(first.waves.n, 0);
  arrive(s);
  assert.equal(checkpointOf2(s), null);
  killRaiders(s);
  run(s, 1);
  placeBarricade(s, 18, 36);
  const second = checkpointOf2(s)!;
  assert.equal(second.waves.n, 1);
  const back = restoreBase2(JSON.parse(JSON.stringify(second)))!;
  assert.deepEqual(back, second);
  assert.equal(back.barricades.length, 1);
  assert.deepEqual(back.waves.sides, ['south', 'west', 'north']);
  arrive(back);
  assert.equal(raidersLeft(back), waveSize(back, 1));
});

test('a damaged or foreign checkpoint is refused', () => {
  const good = (): Record<string, unknown> => JSON.parse(JSON.stringify(createBase2())) as Record<string, unknown>;
  assert.ok(restoreBase2(good()));
  assert.equal(restoreBase2(null), null);
  assert.equal(restoreBase2({}), null);
  assert.equal(restoreBase2({ ...good(), waves: undefined }), null);
  assert.equal(restoreBase2({ ...good(), waves: { ...(good().waves as object), n: 3 } }), null);
  assert.equal(restoreBase2({ ...good(), survivors: [] }), null);
});
