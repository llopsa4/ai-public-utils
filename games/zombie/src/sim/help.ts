import helpData from '../data/help.json';
import { SURVIVOR_NAME, type SurvivorKind } from './mission';
import { traitLine } from './traits';

// The Help panel's contents (DESIGN §27): the approved text in `data/help.json`, filtered to what the current
// scene uses. Pure (no Phaser, no storage): the caller passes `fill`, which turns `{action}` into the live key.

/** The scenes Help knows, as `help.json` names them. */
export type HelpScene = 'intro' | 'm01' | 'base1' | 'm02' | 'base2' | 'hut';

/** One paragraph of a tab. A survivor's paragraph carries a heading (the name) and the trait line. */
export interface HelpEntry {
  heading?: string;
  trait?: string;
  text: string;
}

export interface HelpTab {
  id: string;
  title: string;
  entries: HelpEntry[];
}

interface RawEntry {
  scenes: string[];
  text: string;
  who?: string;
}

/** `titles` renames a tab in the scenes it lists. */
const RAW = helpData.tabs as { id: string; title: string; titles?: Partial<Record<HelpScene, string>>; entries: RawEntry[] }[];

/**
 * The tabs for `scene`, in the order of `help.json`, each with only its entries for that scene. Survivor entries
 * show only for the kinds in `present`, headed by the name and its trait line. *This scene* is the goal entry
 * plus the scene's own start hints (`hints`, already shown nowhere else). Empty tabs are left out.
 */
export function helpTabs(scene: HelpScene, present: readonly SurvivorKind[], hints: readonly string[], fill: (t: string) => string = (t) => t): HelpTab[] {
  const tabs: HelpTab[] = [];
  for (const t of RAW) {
    const entries: HelpEntry[] = [];
    for (const e of t.entries) {
      if (!e.scenes.includes(scene)) continue;
      if (e.who !== undefined) {
        const kind = e.who as SurvivorKind;
        if (!present.includes(kind)) continue;
        const name = SURVIVOR_NAME[kind];
        const trait = traitLine(name);
        entries.push({ heading: name, ...(trait ? { trait } : {}), text: fill(e.text) });
      } else {
        entries.push({ text: fill(e.text) });
      }
    }
    if (t.id === 'scene') for (const h of hints) entries.push({ text: fill(h) });
    if (entries.length > 0) tabs.push({ id: t.id, title: t.titles?.[scene] ?? t.title, entries });
  }
  return tabs;
}
