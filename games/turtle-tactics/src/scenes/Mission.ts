import Phaser from 'phaser';
import rescue from '../data/rescue.json';
import { drawTiles, tileFromPoint, UnitViews } from '../render/board';
import { Overlay } from '../render/overlays';
import type { GuardEvent } from '../sim/ai';
import { isConcealed } from '../sim/alarm';
import { hasLineOfSight, distance, previewAttack, resolveAttack, type AttackKind } from '../sim/combat';
import { parseMap, type MapData, type Point } from '../sim/grid';
import { pathTo } from '../sim/path';
import { createRng, type Roll } from '../sim/rng';
import { endSquadTurn, firstSeenStep, moveOptions, moveUnit } from '../sim/turn';
import { createMission, getUnit, standingAt, TUNING, type MissionState, type Unit } from '../sim/units';
import { riskyTiles } from '../sim/vision';
import { HUD_COMMAND, HUD_STATE, type HudCommand, type HudModel, type Mode } from './Hud';

const NAMES: Record<string, string> = { tide: 'Tide', brick: 'Brick', cog: 'Cog', flip: 'Flip' };

function nameOf(unit: Unit): string {
  if (NAMES[unit.id]) return NAMES[unit.id];
  return unit.kind === 'blade' ? 'Enforcer' : 'Crossbow lookout';
}

/**
 * Sedge's rescue. B4: the squad starts concealed; guards patrol and watch until one spots the squad
 * and raises the alarm, then they hold the pump floor and exit and attack. Draws and sends orders;
 * the rules are in src/sim. `?seed=N` fixes the rolls and `?exposed=1` starts after the alarm.
 */
export class Mission extends Phaser.Scene {
  private state!: MissionState;
  private rng!: Roll;
  private views!: UnitViews;
  private overlay!: Overlay;
  private selectedId: string | null = null;
  private mode: Mode = 'move';
  private hover: Point | null = null;
  private busy = false;
  private log: string[] = [];
  /** The HUD's turn and unit panel, held while a playback runs so it does not show results early. */
  private shown: Pick<HudModel, 'turn' | 'selected' | 'status'> = { turn: 1, selected: null, status: '' };

  constructor() {
    super('Mission');
  }

  create(): void {
    const grid = parseMap(rescue as MapData);
    const params = new URLSearchParams(window.location.search);
    this.state = createMission(grid, { exposed: params.get('exposed') === '1' });
    // A fixed seed under ?seed=N replays a game; otherwise the rolls vary.
    const seedParam = params.get('seed');
    this.rng = createRng(seedParam ? Number(seedParam) : Math.floor(Math.random() * 2 ** 32));
    this.selectedId = 'tide';
    this.mode = 'move';
    this.hover = null;
    this.busy = false;
    this.log = [this.state.alarm ? 'The squad bursts into the pumping station. The alarm is up.' : 'The squad slips into the pumping station, unseen.'];

    drawTiles(this, grid);
    this.overlay = new Overlay(this, grid);
    this.views = new UnitViews(this, grid, this.state);

    this.scene.launch('Hud');
    const onCommand = (cmd: HudCommand) => this.command(cmd);
    const onReady = () => this.refresh();
    this.game.events.on(HUD_COMMAND, onCommand);
    this.game.events.on('tt:hud-ready', onReady);
    this.events.once('shutdown', () => {
      this.game.events.off(HUD_COMMAND, onCommand);
      this.game.events.off('tt:hud-ready', onReady);
      this.scene.stop('Hud');
    });

    this.input.on('pointermove', (p: Phaser.Input.Pointer) => {
      this.hover = tileFromPoint(grid, p.worldX, p.worldY);
      this.refresh();
    });
    this.input.on('pointerdown', (p: Phaser.Input.Pointer) => this.onClick(p));
    const key = (name: string, fn: () => void) => this.input.keyboard!.on(`keydown-${name}`, fn);
    key('ONE', () => this.command({ type: 'mode', mode: 'move' }));
    key('TWO', () => this.command({ type: 'mode', mode: 'melee' }));
    key('THREE', () => this.command({ type: 'mode', mode: 'shuriken' }));
    key('ESC', () => this.command({ type: 'mode', mode: 'move' }));
    key('TAB', () => this.command({ type: 'next' }));
    key('E', () => this.command({ type: 'end' }));
    this.input.keyboard!.addCapture('TAB');

    this.refresh();
  }

  private command(cmd: HudCommand): void {
    if (this.busy) return;
    if (cmd.type === 'mode') this.mode = cmd.mode;
    else if (cmd.type === 'next') this.selectNext();
    else this.endTurn();
    this.refresh();
  }

  private selectNext(): void {
    const squad = this.state.units.filter((u) => u.side === 'squad' && !u.downed);
    if (!squad.length) return;
    const withActions = squad.filter((u) => u.actions > 0);
    const pool = withActions.length ? withActions : squad;
    const i = pool.findIndex((u) => u.id === this.selectedId);
    this.selectedId = pool[(i + 1) % pool.length].id;
    this.mode = 'move';
  }

  private endTurn(): void {
    this.mode = 'move';
    this.say('The guards move.');
    const events = endSquadTurn(this.state, this.rng);
    this.busy = true;
    this.playGuardTurn(events, () => {
      this.busy = false;
      this.say(`Turn ${this.state.turn}.`);
      if (this.selected()?.downed) this.selectNext();
      this.refresh();
    });
  }

  /** Plays the guards' events in order; the sim has already resolved them. */
  private playGuardTurn(events: GuardEvent[], onDone: () => void): void {
    const step = (i: number): void => {
      const event = events[i];
      if (!event) return onDone();
      if (event.type === 'move') {
        this.views.moveAlong(event.unitId, event.path, () => step(i + 1));
        return;
      }
      if (event.type === 'spot') {
        const seen = event.seen.map((id) => nameOf(getUnit(this.state, id))).join(' and ');
        this.say(`${nameOf(getUnit(this.state, event.unitId))} spots ${seen}!`);
        this.refresh();
        this.views.showAlert(event.unitId, 'SPOTTED', () => step(i + 1));
        return;
      }
      if (event.type === 'alarm') {
        this.say(`${nameOf(getUnit(this.state, event.unitId))} raises the alarm! Every guard is alerted.`);
        this.refresh();
        this.views.showAlert(event.unitId, 'ALARM', () => step(i + 1));
        return;
      }
      const r = event.result;
      const attacker = getUnit(this.state, r.preview.attackerId);
      const target = getUnit(this.state, r.preview.targetId);
      const verb = r.preview.kind === 'shot' ? 'shoots at' : 'strikes';
      const outcome = r.hit ? `hits for ${r.dealt}${r.targetDowned ? `. ${nameOf(target)} is down` : ''}` : 'misses';
      this.say(`${nameOf(attacker)} ${verb} ${nameOf(target)} (${r.preview.chance}%): ${outcome}.`);
      this.refresh();
      this.views.playAttack(r, () => step(i + 1));
    };
    step(0);
  }

  private say(line: string): void {
    this.log.push(line);
    if (this.log.length > 12) this.log.shift();
  }

  private selected(): Unit | null {
    return this.selectedId ? getUnit(this.state, this.selectedId) : null;
  }

  private attackKind(): AttackKind | null {
    return this.mode === 'melee' || this.mode === 'shuriken' ? this.mode : null;
  }

  private onClick(p: Phaser.Input.Pointer): void {
    if (this.busy) return;
    if (p.rightButtonDown()) {
      this.mode = 'move';
      this.refresh();
      return;
    }
    const tile = tileFromPoint(this.state.grid, p.worldX, p.worldY);
    if (!tile) return;
    const clicked = standingAt(this.state, tile.x, tile.y);
    const me = this.selected();

    if (clicked?.side === 'squad') {
      this.selectedId = clicked.id;
      this.mode = 'move';
    } else if (me && !me.downed) {
      const kind = this.attackKind();
      if (kind && clicked?.side === 'guard') this.attack(me, clicked, kind);
      else if (!kind) this.walk(me, tile);
    }
    this.refresh();
  }

  private walk(me: Unit, tile: Point): void {
    const result = moveUnit(this.state, me.id, tile.x, tile.y);
    if (!result.ok) return;
    this.busy = true;
    this.say(`${nameOf(me)} ${result.cost === 2 ? 'dashes' : 'moves'}.`);
    if (result.spottedBy.length) {
      const by = result.spottedBy.map((id) => nameOf(getUnit(this.state, id))).join(' and ');
      this.say(`${by} ${result.spottedBy.length > 1 ? 'spot' : 'spots'} ${nameOf(me)}! Down ${result.spottedBy.length > 1 ? 'them' : 'the witness'} before the guards' turn, or the alarm sounds.`);
    }
    // Show the unit at its start while the sim has already moved: slide it along the path.
    this.views.moveAlong(me.id, result.path, () => {
      this.busy = false;
      this.refresh();
    });
  }

  private attack(me: Unit, target: Unit, kind: AttackKind): void {
    if (!previewAttack(this.state, me.id, target.id, kind).allowed) return;
    const r = resolveAttack(this.state, me.id, target.id, kind, this.rng());
    const verb = kind === 'melee' ? 'strikes' : 'throws a shuriken at';
    const outcome = r.hit ? `hits for ${r.dealt}${r.targetDowned ? ' and downs them' : ''}` : 'misses';
    this.say(`${nameOf(me)} ${verb} ${nameOf(target)} (${r.preview.chance}%): ${outcome}.`);
    this.mode = 'move';
  }

  private refresh(): void {
    const { grid } = this.state;
    const me = this.selected();
    const kind = this.attackKind();
    this.overlay.clear();
    // While a move or the guards' turn plays back, the views trail the sim; sync once it ends.
    if (!this.busy) this.views.sync(this.state, this.selectedId);
    let hint = '';

    if (me && !me.downed && !this.busy) {
      if (!kind) {
        const options = moveOptions(this.state, me.id);
        this.overlay.showMoves(options);
        this.overlay.showRisk(options, riskyTiles(this.state));
        const hover = this.hover;
        const option = hover ? options.get(`${hover.x},${hover.y}`) : undefined;
        if (hover && option) {
          const path = pathTo(this.state, me, hover, option.steps);
          if (path) {
            const seenAt = firstSeenStep(this.state, path);
            const walked = seenAt < 0 ? path.length : seenAt + 1;
            const cost: 1 | 2 = walked <= TUNING.moveRange ? 1 : 2;
            this.overlay.showPath(me, path, cost, seenAt);
            const verb = cost === 1 ? `Move ${walked} tiles (1 action)` : `Dash ${walked} tiles (both actions)`;
            hint = seenAt < 0 ? verb : `${verb}, stopping where a guard sees it: spotted.`;
          }
        }
      } else {
        if (me.actions > 0) this.overlay.showAttackRange(this.attackReach(me, kind));
        const targets = this.state.units
          .filter((u) => u.side === 'guard' && !u.downed)
          .map((u) => ({ preview: previewAttack(this.state, me.id, u.id, kind), at: u as Point, unit: u }));
        this.overlay.showTargets(targets.filter((t) => t.preview.allowed));
        const hovered = this.hover ? targets.find((t) => t.at.x === this.hover!.x && t.at.y === this.hover!.y) : undefined;
        if (hovered) {
          const p = hovered.preview;
          const what = kind === 'melee' ? 'Melee' : 'Shuriken';
          hint = p.allowed ? `${what} on ${nameOf(hovered.unit)}: ${p.chance}% to hit, ${p.damage} damage. Ends ${nameOf(me)}'s turn.` : `${what}: ${p.reason}`;
        } else if (!me.actions) {
          hint = 'No actions left.';
        } else {
          hint = kind === 'melee' ? 'Click an adjacent guard to strike.' : `Click a guard in view (reach ${TUNING.shuriken.range}).`;
        }
      }
    }

    if (!this.busy) {
      this.shown = {
        turn: this.state.turn,
        status: this.status(),
        selected: me && {
          name: nameOf(me),
          hp: me.hp,
          maxHp: me.maxHp,
          actions: me.actions,
          maxActions: TUNING.actionsPerTurn,
          shuriken: me.shuriken,
          downed: me.downed,
        },
      };
    }
    const model: HudModel = { title: grid.name, ...this.shown, mode: this.mode, hint, log: this.log };
    this.game.events.emit(HUD_STATE, model);
  }

  /** The squad's concealment, for the HUD. */
  private status(): string {
    if (this.state.alarm) return 'ALARM: the guards hold the pump floor and exit';
    if (isConcealed(this.state)) return 'Concealed';
    return 'SPOTTED: down the witness this turn';
  }

  /** Tiles the selected attack could reach, to tint before choosing a target. */
  private attackReach(me: Unit, kind: AttackKind): Point[] {
    const { grid } = this.state;
    const tiles: Point[] = [];
    for (let y = 0; y < grid.height; y++) {
      for (let x = 0; x < grid.width; x++) {
        if (grid.tiles[y][x] === 'wall' || (x === me.x && y === me.y)) continue;
        const near = kind === 'melee' ? Math.abs(x - me.x) + Math.abs(y - me.y) === 1 : distance(me, { x, y }) <= TUNING.shuriken.range && hasLineOfSight(this.state, me, { x, y });
        if (near) tiles.push({ x, y });
      }
    }
    return tiles;
  }
}
