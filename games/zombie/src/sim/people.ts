// The People panel's rows (DESIGN §28 *Screen*): everyone, with their job, health and wounds (a bite only once the
// infirmary has found it). The named one each; the
// unnamed townsfolk counted by job and health. Pure TypeScript, no Phaser.
import { typeOf } from './build';
import { woundLeft } from './defense';
import type { HutState } from './hut';
import { BUILDERS, LEADS, badlyWounded, inCamp } from './leads';
import defense from '../data/defense.json';
import { SURVIVOR_NAME, type Survivor } from './mission';
import type { Townsperson } from './town';

export interface NamedRow {
  name: string;
  job: string;
  health: string;
}

export interface TownRow {
  n: number;
  job: string;
  health: string;
}

const join = (first: string, ...rest: (string | false)[]): string => [first, ...rest.filter(Boolean)].join(', ');

function namedJob(s: HutState, u: Survivor): string {
  const post = s.camp.leads[u.id];
  if (post === undefined) return u.kind === 'scout' ? 'Scout (waits for the map board)' : 'No post';
  const b = s.camp.buildings.find((x) => x.id === post);
  const where = b ? typeOf(b).name.toLowerCase() : 'builders';
  const off = badlyWounded(u) ? ' (wounded: no bonus)' : inCamp(s, u) ? '' : ' (away: no bonus)';
  return `${LEADS[u.kind]!.title}, ${where}${off}`;
}

function namedHealth(s: HutState, u: Survivor): string {
  const k = s.upkeep.named[u.id];
  const left = woundLeft(s, u.id);
  const down = left === null ? 'Badly wounded, carried in at dawn' : `Badly wounded, ${left} ${left === 1 ? 'day' : 'days'} to go`;
  const body = badlyWounded(u) ? down : u.hp < u.maxHp ? 'Wounded' : 'Well';
  return join(body, !!k && k.missed > 0 && 'hungry', !!k?.cold && 'cold');
}

export const namedRows = (s: HutState): NamedRow[] => s.survivors.map((u) => ({ name: SURVIVOR_NAME[u.kind], job: namedJob(s, u), health: namedHealth(s, u) }));

function townJob(s: HutState, p: Townsperson): string {
  if (s.tick < p.waitUntil) return 'Waiting apart (bite check)';
  if (p.post === BUILDERS || p.post === 'builder') return 'Builder';
  if (p.post === 'guard') return 'Guard, walls';
  const b = s.camp.buildings.find((x) => x.id === p.post);
  return b ? typeOf(b).name : 'Idle';
}

function townHealth(p: Townsperson): string {
  const body = p.sick ? (p.bed ? 'Sick, in bed' : 'Sick, no bed') : p.hp < defense.townHp ? 'Wounded' : 'Well';
  return join(body, p.missed > 0 && 'hungry', p.cold && 'cold', !!p.bitten?.found && 'bite found');
}

/** The townsfolk counted by job and health: builders first, then each workplace, then the idle. */
export function townRows(s: HutState): TownRow[] {
  const rows = new Map<string, TownRow>();
  for (const p of s.town.people) {
    const job = townJob(s, p);
    const health = townHealth(p);
    const key = `${job}|${health}`;
    const row = rows.get(key);
    if (row) row.n++;
    else rows.set(key, { n: 1, job, health });
  }
  const rank = (job: string): number => (job === 'Builder' ? 0 : job === 'Idle' ? 2 : 1);
  return [...rows.values()].sort((a, b) => rank(a.job) - rank(b.job) || a.job.localeCompare(b.job) || a.health.localeCompare(b.health));
}
