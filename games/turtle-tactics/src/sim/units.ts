/** Units and mission state. Pure TypeScript: no Phaser import. */
import tuningData from '../data/tuning.json';
import type { Grid, Point } from './grid';

export type UnitKind = 'turtle' | 'blade' | 'lookout';
export type Side = 'squad' | 'guard';

export interface Tuning {
  actionsPerTurn: number;
  moveRange: number;
  dashRange: number;
  minChance: number;
  maxChance: number;
  melee: { baseChance: number; damage: number };
  shuriken: { baseChance: number; damage: number; range: number; falloffPerTile: number; ammo: number };
  bladeMelee: { baseChance: number; damage: number };
  lookoutShot: { baseChance: number; damage: number; range: number; falloffPerTile: number };
  /** Tiles a blade patrol walks in one guard turn. */
  patrolStep: number;
  /** Sight radius in tiles for each kind of guard (vision.ts). */
  sight: { blade: number; lookout: number };
  /** After the alarm, how far (in steps) a blade leaves its post to reach a turtle. */
  holdRange: number;
  units: Record<UnitKind, { hp: number; defense: number }>;
}

export const TUNING = tuningData as unknown as Tuning;

export interface Unit extends Point {
  id: string;
  side: Side;
  kind: UnitKind;
  hp: number;
  maxHp: number;
  actions: number;
  shuriken: number;
  downed: boolean;
  /** A guard's patrol waypoints (empty for the squad and for lookouts). */
  route: Point[];
  /** The waypoint the guard is walking toward. */
  routeIndex: number;
  /** The tile a guard holds after the alarm (its start tile for the squad). */
  post: Point;
  /** A guard who has seen the squad or been attacked. Always false for the squad. */
  alerted: boolean;
}

export interface MissionState {
  grid: Grid;
  units: Unit[];
  /** The squad's turn number, starting at 1. */
  turn: number;
  /** True once the alarm has sounded: every guard is alerted and hostile. */
  alarm: boolean;
}

export interface MissionOptions {
  /** Start with the squad exposed: the alarm has already sounded. */
  exposed?: boolean;
}

export function createMission(grid: Grid, options: MissionOptions = {}): MissionState {
  const units: Unit[] = [
    ...grid.turtles.map((t): Unit => makeUnit(t.id, 'squad', 'turtle', t)),
    ...grid.guards.map((g): Unit => ({ ...makeUnit(g.id, 'guard', g.kind, g), route: g.route.map((p) => ({ ...p })), post: { ...g.post } })),
  ];
  const exposed = options.exposed ?? false;
  if (exposed) for (const u of units) if (u.side === 'guard') u.alerted = true;
  return { grid, units, turn: 1, alarm: exposed };
}

function makeUnit(id: string, side: Side, kind: UnitKind, at: Point): Unit {
  const hp = TUNING.units[kind].hp;
  return {
    id,
    side,
    kind,
    x: at.x,
    y: at.y,
    hp,
    maxHp: hp,
    actions: side === 'squad' ? TUNING.actionsPerTurn : 0,
    shuriken: kind === 'turtle' ? TUNING.shuriken.ammo : 0,
    downed: false,
    route: [],
    routeIndex: 0,
    post: { x: at.x, y: at.y },
    alerted: false,
  };
}

export function getUnit(state: MissionState, id: string): Unit {
  const unit = state.units.find((u) => u.id === id);
  if (!unit) throw new Error(`No unit "${id}".`);
  return unit;
}

/** The standing (not downed) unit on a tile, if any. */
export function standingAt(state: MissionState, x: number, y: number): Unit | undefined {
  return state.units.find((u) => !u.downed && u.x === x && u.y === y);
}
