# Requesting and handling Coronela work

How Codex and Claude interpret every Coronela request, followed by fill-in templates.
Ownership, handoffs, approval and hand-over phrases are in the shared [workflow](../WORKFLOW.md).
Game decisions are in [DESIGN.md](DESIGN.md) (settled decisions only).

## Stages

Begin each request with its stage. If unclear, assume the smallest stage that answers it and say
which one you assumed. Never move to a later stage (spec, code, final art) uninvited.

- **DESIGN:** propose a character, chapter, mission, enemy, rule or system; no code. One recommended
  option, short outline, numbers where they matter, data shape if it adds data, art needs listed but
  not produced. Settled results go to DESIGN.md and new rows to PLAN.md, nothing else.
- **WRITE:** player-facing text (dialogue, briefings, historical notes, names, menus, hints), in
  English (DESIGN §11). Short, in a serious, restrained tone (DESIGN §8), checked against
  [HISTORY.md](HISTORY.md).
- **BUILD:** implement an approved design or PLAN.md unit: only the requested behaviour, grey
  stand-ins unless approved art exists, no unrelated polish. Report what still needs checking by hand.
- **CHANGE:** revise one existing element while preserving the rest; names what it must keep.
- **REVIEW:** inspect only the named material: up to three problems, each with its player effect and
  a proposed fix (or none found), plus what was checked vs assumed. No fixes.
- **RESEARCH:** Claude finds and records historical facts in [HISTORY.md](HISTORY.md), each with a
  source; no design or code.
- **ART:** Claude writes the brief for one model, scene or animation, with period references; Codex
  builds it in Blender or sources it from a CC0 library, cleans it up, exports and installs it.

## Standing rules

- **Readable tactics** (DESIGN §6): judge every battle change from the game camera; cover, line of
  sight, threats and remaining action points must read at a glance.
- **Close-up honesty** (DESIGN §5): tableau scenes show the models up close; judge faces, hands and
  costume at that distance.
- **Data-driven content:** a new character, enemy, mission, scene or line of dialogue is a data entry
  plus its model, with code only for new behaviour. Tuning numbers live in `data/`.
- **Performance first** on the [target laptop](../HARDWARE.md): measure, do not assume, especially
  tableau lighting and battles at peak unit count.
- **Historical accuracy:** real events, places and people follow [HISTORY.md](HISTORY.md); anything
  invented is marked as invented in DESIGN.md. Treat all sides of the war respectfully; no modern
  political slogans or caricatures; no gore (DESIGN §8).
- **Free software and assets only.**
- **Missing fields:** fill them from the game and guides. Ask one blocking question only when the
  answer would change the result; otherwise state the assumption. Substantial unsettled ideas are
  grilled one question at a time ([repository instructions](../../AGENTS.md#working-with-the-user)).
- **Never commit or push** unless the user explicitly asks in that message.

## Spend less usage on each request

- **One task unit per session.** A unit names its stage, files to read, files to write and a "done
  when" check. Do not widen it.
- **Read only what the unit lists,** DESIGN.md by `§n`, other units' code by exported signatures.
- **Stop at approval gates** (camera approval, art approvals, Gate 1) instead of building ahead.
- **Leave the next session cheap:** end by updating WORKLOG.md *Next action* (three lines or fewer),
  the PLAN.md row status and your handoff file.
- **Every plan names a model for each unit** and ends with `Implement with: <model>`, using the
  cheapest that can do the work well:

  | Model | Use for |
  |---|---|
  | Haiku | Mechanical edits from a precise spec: recording decisions, data entries, WORKLOG/handoff updates, renames, running tests and exports |
  | Sonnet | Most BUILD and CHANGE units with a clear spec, WRITE, RESEARCH, routine REVIEW |
  | Opus | DESIGN of story, systems and missions, camera, combat rules and AI, hard bugs, performance |

  Blender production and asset sourcing stay with Codex. If a unit is harder than its model can
  manage, stop and say so.

## Templates

```text
BUILD task Cn from PLAN.md.
```

```text
DESIGN [character / chapter / mission / enemy / rule / system].
Player experience: [...]. When: [chapter]. Must include: [...]. Must preserve: [...].
```

```text
WRITE [scene / dialogue / briefing] for chapter [n].
Who speaks: [...]. What happens: [...]. Choices: [...].
```

```text
CHANGE the behaviour of [camera, combat rule, enemy, hub, scene...].
When I: [input]. Currently: [...]. I want: [...]. It must still: [...].
Done when: [2-3 concrete examples].
```

```text
RESEARCH [topic, e.g. the guild companies of the Coronela, Bourbon grenadier kit].
```

```text
REVIEW [one element or change]. Focus on [readability / balance / historical accuracy / performance].
```
