import assert from 'node:assert/strict';
import { test } from 'node:test';
import { checkpointOf, createBase, stepBase } from '../src/sim/base';
import { checkpointOf2, createBase2, stepBase2 } from '../src/sim/base2';
import {
  SAVE_KEY,
  SCENES,
  STAGES,
  TITLES,
  type StorageLike,
  clearSave,
  hasSlot,
  loadCampaign,
  newCampaign,
  parseSave,
  saveCampaign,
  toBase1,
  toBase2,
  toHut,
  toMission1,
  toMission2,
  withCassGun,
  withCheckpoint,
} from '../src/sim/campaign';

/** An in-memory stand-in for localStorage. */
function fakeStorage(): StorageLike & { data: Map<string, string> } {
  const data = new Map<string, string>();
  return {
    data,
    getItem: (k) => data.get(k) ?? null,
    setItem: (k, v) => void data.set(k, v),
    removeItem: (k) => void data.delete(k),
  };
}

test('a new campaign starts at the Intro and every stage has a scene and a title', () => {
  const c = newCampaign();
  assert.equal(c.stage, 'intro');
  assert.deepEqual([...STAGES], ['intro', 'mission1', 'base1', 'mission2', 'base2', 'hut']);
  assert.deepEqual(STAGES.map((s) => SCENES[s].key), ['Intro', 'Mission', 'Base', 'Mission', 'Base', 'Base']);
  assert.deepEqual(SCENES.hut, { key: 'Base', data: { hut: true }, card: 'Hut' }); // Ray's hut card leads straight in (DESIGN §28)
  assert.deepEqual(SCENES.mission2, { key: 'Mission', data: { mission: 'm02' }, card: 'Mission2' });
  assert.deepEqual(SCENES.base2, { key: 'Base', data: { base2: true }, card: 'Base2' });
  for (const s of STAGES) assert.ok(TITLES[s].length > 0, s);
});

test('the story advances Intro -> Mission 1 -> Base 1 and carries resources; the old campaign is untouched', () => {
  const c = newCampaign();
  const m = toMission1(c, 2);
  assert.equal(m.stage, 'mission1');
  assert.equal(m.ammo, 2);
  assert.equal(c.stage, 'intro');
  const b = toBase1(m, { food: 5, scrap: 4, ammo: 6 });
  assert.equal(b.stage, 'base1');
  assert.deepEqual([b.food, b.scrap, b.ammo], [5, 4, 6]);
  assert.equal(m.food, 0);
});

test('Base 1 starts with what Mission 1 carried over', () => {
  const b = toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 });
  const s = createBase({ food: b.food, scrap: b.scrap, ammo: b.ammo, calm: true });
  assert.deepEqual([s.food, s.scrap, s.ammo], [5, 4, 6]);
});

test('save and load round-trip the campaign under deadwoods.save', () => {
  const st = fakeStorage();
  assert.equal(loadCampaign(st), null);
  const c = toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 });
  assert.equal(saveCampaign(st, c), true);
  assert.ok(st.data.has(SAVE_KEY));
  assert.deepEqual(loadCampaign(st), c);
  clearSave(st);
  assert.equal(loadCampaign(st), null);
});

test('the slice-era v1 save is not resumed, but the slot is kept', () => {
  const st = fakeStorage();
  const v1 = JSON.stringify({ version: 1, food: 5, scrap: 2, missionsDone: 0, barricades: [] });
  st.setItem(SAVE_KEY, v1);
  assert.equal(loadCampaign(st), null);
  assert.equal(st.data.get(SAVE_KEY), v1); // never erased by loading
  assert.equal(hasSlot(st), true); // so New Game knows to ask before replacing it
});

test('an unreadable slot is kept untouched across loads; only an explicit save replaces it', () => {
  const st = fakeStorage();
  assert.equal(hasSlot(st), false);
  st.setItem(SAVE_KEY, 'not json');
  assert.equal(loadCampaign(st), null);
  assert.equal(loadCampaign(st), null);
  assert.equal(st.data.get(SAVE_KEY), 'not json');
  assert.equal(hasSlot(st), true);
  saveCampaign(st, newCampaign()); // New Game after the confirmation
  assert.deepEqual(loadCampaign(st), newCampaign());
  assert.equal(hasSlot(undefined), false);
  assert.equal(hasSlot({ getItem: () => { throw new Error('blocked'); }, setItem: () => {}, removeItem: () => {} }), false);
});

test('winning Base 1 saves Mission 2 with the ammo and scrap left; Cass keeps her pistol (DESIGN §18)', () => {
  const st = fakeStorage();
  const b = withCheckpoint(withCassGun(toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 })), createBase());
  const m = toMission2(b, { food: 1, scrap: 9, ammo: 1 });
  assert.equal(b.stage, 'base1'); // the old campaign is not changed
  assert.deepEqual([m.stage, m.food, m.scrap, m.ammo, m.cassGun, m.checkpoint, m.start], ['mission2', 1, 9, 1, true, null, null]);
  saveCampaign(st, m);
  assert.deepEqual(loadCampaign(st), m);
  assert.equal(SCENES[m.stage]?.key, 'Mission');
});

test('the save is a clean v3: v2 saves, the old end page and "Base 1 held" are not read (DESIGN §28 Saves)', () => {
  const c = withCassGun(toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 }));
  assert.equal(c.version, 3);
  assert.deepEqual(parseSave(JSON.stringify(c)), c);
  assert.equal(parseSave(JSON.stringify({ ...c, version: 2 })), null);
  assert.equal(parseSave(JSON.stringify({ ...c, stage: 'done' })), null);
  assert.equal(parseSave(JSON.stringify({ ...c, stage: 'end' })), null);
  assert.equal(parseSave(JSON.stringify({ ...c, cassGun: false, stage: 'mission2' }))!.cassGun, true); // hers from Base 1 on
});

test('winning Mission 2 saves Base 2 with its end; winning Base 2 saves the hut with what is left', () => {
  const st = fakeStorage();
  const m = toMission2(withCassGun(toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 })), { food: 5, scrap: 2, ammo: 3 });
  const start = [
    { id: 'fighter', x: 40, y: 30, facing: [1, 0] as [number, number] },
    { id: 'tinkerer', x: 41, y: 30, facing: [0, 1] as [number, number] },
  ];
  const b = toBase2(m, { food: 5, scrap: 14, ammo: 15, start });
  assert.deepEqual([b.stage, b.scrap, b.ammo, b.cassGun, b.checkpoint], ['base2', 14, 15, true, null]);
  assert.deepEqual(b.start, start);
  assert.equal(m.stage, 'mission2'); // the old campaign is not changed
  saveCampaign(st, b);
  const back = loadCampaign(st)!;
  assert.deepEqual(back, b);
  // Base 2 starts with that stock and everyone on their end tiles, Theo too
  const s = createBase2({ ammo: back.ammo, scrap: back.scrap, start: back.start });
  assert.equal(s.scrap, 14);
  assert.equal(s.ammo, 15);
  const theo = s.survivors.find((u) => u.id === 'tinkerer')!;
  assert.deepEqual([theo.x, theo.y, ...theo.facing], [41, 30, 0, 1]);

  const h = toHut(withCheckpoint(back, createBase2()), { scrap: 6, ammo: 9 });
  assert.deepEqual([h.stage, h.food, h.scrap, h.ammo, h.cassGun, h.checkpoint, h.start], ['hut', 5, 6, 9, true, null, null]);
  assert.deepEqual(SCENES[h.stage], SCENES.hut);
  saveCampaign(st, h);
  assert.deepEqual(loadCampaign(st), h); // a reload resumes the hut
  assert.equal(back.stage, 'base2'); // the old campaign is not changed
});

test('the Base 2 wave checkpoint is saved, survives a reload, and a damaged one is dropped alone', () => {
  const st = fakeStorage();
  const s = createBase2({ sides: ['north', 'east', 'west'] });
  for (const u of s.survivors) u.hp = u.maxHp = 100000;
  for (let i = 0; i < 20000 && s.waves.n < 1; i++) {
    stepBase2(s);
    for (const e of s.enemies) if (e.kind === 'human') e.hp = 0; // each raider falls at once
  }
  assert.equal(s.waves.n, 1);
  const cp = checkpointOf2(s)!;
  assert.ok(cp);
  const c = withCheckpoint(toBase2(newCampaign(), { food: 0, scrap: 3, ammo: 4 }), cp);
  saveCampaign(st, c);
  const back = loadCampaign(st)!;
  assert.equal(back.stage, 'base2');
  assert.deepEqual(back.checkpoint, cp);
  const broken = JSON.parse(JSON.stringify(c)) as Record<string, any>;
  broken.checkpoint.waves.n = 9;
  const r = parseSave(JSON.stringify(broken))!;
  assert.deepEqual([r.stage, r.scrap, r.ammo, r.checkpoint], ['base2', 3, 4, null]);
  // a Base 1 checkpoint does not fit Base 2, nor the other way round
  assert.equal(parseSave(JSON.stringify({ ...c, stage: 'base1' }))!.checkpoint, null);
});

test('a missing, damaged or foreign save is ignored instead of crashing', () => {
  const good = JSON.stringify(newCampaign());
  assert.notEqual(parseSave(good), null);
  for (const bad of [
    null,
    '',
    'not json',
    '42',
    'null',
    '{}',
    JSON.stringify({ ...newCampaign(), version: 1 }),
    JSON.stringify({ ...newCampaign(), version: 99 }),
    JSON.stringify({ ...newCampaign(), stage: 'base3' }),
    JSON.stringify({ ...newCampaign(), stage: undefined }),
    JSON.stringify({ ...newCampaign(), food: -1 }),
    JSON.stringify({ ...newCampaign(), scrap: 'lots' }),
    JSON.stringify({ ...newCampaign(), ammo: 1.5 }),
  ]) {
    assert.equal(parseSave(bad), null, String(bad));
  }
});

test('blocked or throwing storage never throws and reports the failed save', () => {
  const broken: StorageLike = {
    getItem: () => {
      throw new Error('blocked');
    },
    setItem: () => {
      throw new Error('blocked');
    },
    removeItem: () => {
      throw new Error('blocked');
    },
  };
  assert.equal(saveCampaign(broken, newCampaign()), false);
  assert.equal(loadCampaign(broken), null);
  assert.doesNotThrow(() => clearSave(broken));
  assert.equal(saveCampaign(undefined, newCampaign()), false);
  assert.equal(loadCampaign(undefined), null);
});

test('the whole flow: a save at each scene start resumes at that scene', () => {
  const st = fakeStorage();
  let c = newCampaign();
  saveCampaign(st, c); // New Game
  assert.equal(SCENES[loadCampaign(st)!.stage]?.key, 'Intro');
  c = toMission1(c, 2); // the Intro ends
  saveCampaign(st, c);
  assert.equal(SCENES[loadCampaign(st)!.stage]?.key, 'Mission');
  assert.equal(loadCampaign(st)!.ammo, 2);
  c = toBase1(c, { food: 5, scrap: 4, ammo: 6 }); // Mission 1 is won
  saveCampaign(st, c);
  const back = loadCampaign(st)!;
  assert.equal(SCENES[back.stage]?.key, 'Base');
  assert.deepEqual([back.food, back.scrap, back.ammo], [5, 4, 6]);
  c = toMission2(c, { food: 5, scrap: 7, ammo: 2 }); // Base 1 is won
  saveCampaign(st, c);
  assert.deepEqual(SCENES[loadCampaign(st)!.stage], SCENES.mission2);
  c = toBase2(c, { food: 5, scrap: 19, ammo: 14 }); // Mission 2 is won
  saveCampaign(st, c);
  assert.deepEqual(SCENES[loadCampaign(st)!.stage], SCENES.base2);
  c = toHut(c, { scrap: 3, ammo: 4 }); // Base 2 is won
  saveCampaign(st, c);
  assert.deepEqual(SCENES[loadCampaign(st)!.stage], SCENES.hut);
  for (const s of STAGES) assert.ok(TITLES[s].length > 0, s);
});

test('the Cass gun flag starts false, survives the save, and a save without it reads as false', () => {
  const st = fakeStorage();
  const c = toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 });
  assert.equal(c.cassGun, false);
  const g = withCassGun(c);
  assert.equal(g.cassGun, true);
  assert.equal(c.cassGun, false); // the old campaign is not changed
  saveCampaign(st, g);
  assert.equal(loadCampaign(st)!.cassGun, true);
  const { cassGun: _drop, ...old } = c; // a slot without the flag
  assert.equal(parseSave(JSON.stringify(old))!.cassGun, false);
  assert.equal(parseSave(JSON.stringify({ ...c, cassGun: 'yes' }))!.cassGun, false);
});

test('the herd checkpoint is saved with the campaign, survives a reload, and every stage change drops it', () => {
  const st = fakeStorage();
  const base1 = toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 });
  assert.equal(base1.checkpoint, null);
  const s = createBase({ food: 5, scrap: 4, ammo: 6 });
  for (const u of s.survivors) u.hp = u.maxHp = 100000; // roamers must not end the run first
  for (let i = 0; i < 3100 && !s.herd.warned; i++) stepBase(s);
  assert.equal(s.herd.warned, true);
  const c = withCheckpoint(base1, checkpointOf(s));
  assert.equal(base1.checkpoint, null); // the old campaign is not changed
  saveCampaign(st, c);
  const back = loadCampaign(st)!;
  assert.deepEqual(back.checkpoint, s);
  assert.equal(withCassGun(back).checkpoint !== null, true); // the arrival beat keeps it
  assert.equal(withCheckpoint(back, null).checkpoint, null);
  assert.equal(toMission2(back, { food: 1, scrap: 1, ammo: 1 }).checkpoint, null); // Base 1 won
  assert.equal(toHut(back, { scrap: 1, ammo: 1 }).checkpoint, null);
  assert.equal(toBase1(toMission1(back, 1), { food: 1, scrap: 1, ammo: 1 }).checkpoint, null);
});

test('a damaged checkpoint is dropped alone: the rest of the save still loads, and only Base 1 keeps one', () => {
  const s = createBase();
  for (const u of s.survivors) u.hp = u.maxHp = 100000; // roamers must not end the run first
  for (let i = 0; i < 3100 && !s.herd.warned; i++) stepBase(s);
  assert.equal(s.herd.warned, true);
  const c = withCheckpoint(toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 }), checkpointOf(s));
  const broken = JSON.parse(JSON.stringify(c)) as Record<string, any>;
  broken.checkpoint.survivors.length = 1;
  const r = parseSave(JSON.stringify(broken))!;
  assert.equal(r.stage, 'base1');
  assert.deepEqual([r.food, r.scrap, r.ammo], [5, 4, 6]);
  assert.equal(r.checkpoint, null);
  assert.equal(parseSave(JSON.stringify({ ...c, checkpoint: 'x' }))!.checkpoint, null);
  const { checkpoint: _drop, ...old } = c; // a save written before checkpoints existed
  assert.equal(parseSave(JSON.stringify(old))!.checkpoint, null);
  assert.equal(parseSave(JSON.stringify({ ...c, stage: 'mission1' }))!.checkpoint, null);
});

test('Mission 1\'s end tiles and facings carry to Base 1, are saved, and Continue and Replay use them (DESIGN §12)', () => {
  const st = fakeStorage();
  const start = [
    { id: 'fighter', x: 12, y: 14, facing: [1, 0] as [number, number] },
    { id: 'scout', x: 13, y: 14, facing: [0, -1] as [number, number] },
  ];
  const c = toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6, start });
  assert.deepEqual(c.start, start);
  assert.notEqual(c.start![0], start[0]); // a copy, not the caller's objects
  saveCampaign(st, c);
  const back = loadCampaign(st)!;
  assert.deepEqual(back.start, start);
  const s = createBase({ calm: true, start: back.start });
  assert.deepEqual(s.survivors.slice(0, 2).map((u) => [u.id, u.x, u.y, ...u.facing]), [['fighter', 12, 14, 1, 0], ['scout', 13, 14, 0, -1]]); // Ray and June have no pose here: their usual tiles
  assert.equal(toMission1(back, 1).start, null); // a replayed Mission 1 forgets the old end tiles
});

test('a save without poses, or with damaged ones, still loads and starts Base 1 at the usual tiles', () => {
  const c = toBase1(toMission1(newCampaign(), 2), { food: 5, scrap: 4, ammo: 6 });
  assert.equal(c.start, null);
  const { start: _drop, ...old } = c; // a v2 slot written before the poses existed
  assert.equal(parseSave(JSON.stringify(old))!.start, null);
  for (const bad of ['x', [{ id: 'a', x: 1, y: 2 }], [{ id: 'a', x: 'q', y: 2, facing: [0, 1] }], [{ id: 'a', x: 1, y: 2, facing: [0] }], [null]]) {
    const got = parseSave(JSON.stringify({ ...c, start: bad }));
    assert.ok(got, 'the save itself loads');
    assert.equal(got.start, null);
  }
});
