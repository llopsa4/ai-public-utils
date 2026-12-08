import type Phaser from 'phaser';
import type { Bench } from './scenes/Bench';
import type { BuildWorld } from './sim/build';
import type { Clock } from './sim/clock';
import type { Combat } from './sim/combat';
import type { Economy } from './sim/produce';
import type { Repair } from './sim/repair';
import type { Research } from './sim/research';
import type { Run } from './sim/run';
import type { Unlocks } from './sim/unlocks';
import type { Waves } from './sim/waves';

declare global {
  interface Window {
    /** Set by `?debug` and `?bench`: browser checks and automation reach the game here. `state` and `step(n)` (n sim ticks) come from the Game scene; later units extend them. */
    lp?: {
      game: Phaser.Game;
      bench?: { scene: Bench; setCount(n: number): void };
      state?: { world: BuildWorld; economy: Economy; clock: Clock; waves: Waves; combat: Combat; repair: Repair; run: Run; unlocks: Unlocks; research: Research };
      step?: (n: number) => void;
    };
  }
}

export {};
