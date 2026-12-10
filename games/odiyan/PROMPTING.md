# Requesting and handling Odiyan work

How Codex and Claude interpret every Odiyan request, followed by fill-in templates.
Ownership, handoffs, approval and hand-over phrases are in the shared [workflow](../WORKFLOW.md).
Game decisions are in [DESIGN.md](DESIGN.md) (settled decisions only).

## Stages

Begin each request with its stage. If unclear, assume the smallest stage that answers it and say
which one you assumed. Never move to a later stage (spec, code, final art) uninvited.

- **DESIGN:** propose a mission, map, guard type, tool, ability or system; no code. One recommended
  option, short outline, numbers where they matter, data shape if it adds data, art needs listed but
  not produced. Settled results go to DESIGN.md and new rows to PLAN.md, nothing else.
- **WRITE:** player-facing text (briefings, objectives, guard barks, menus, hints). English, short.
- **BUILD:** implement an approved design or PLAN.md unit: only the requested behaviour, grey
  stand-ins unless approved art exists, no unrelated polish. Report what still needs checking by hand.
- **CHANGE:** revise one existing element while preserving the rest; names what it must keep.
- **REVIEW:** inspect only the named material: up to three problems, each with its player effect and
  a proposed fix (or none found), plus what was checked vs assumed. No fixes.
- **ART:** Claude writes the brief for one model or animation; Codex sources it from Quaternius or
  builds it in Blender, cleans it up, exports and installs it.

## Standing rules

- **Readable stealth:** the player must always be able to tell why they were seen or heard. Vision,
  noise and alert state are shown on screen; judge every change from the game camera.
- **Fair detection:** guards perceive only through the modelled senses; no hidden omniscience.
- **Data-driven content:** a new guard type, tool or mission is a data entry plus its model, with code
  only for new behaviour. Tuning numbers live in `data/`.
- **Performance first** on the [target laptop](../HARDWARE.md): measure, do not assume, especially
  line-of-sight checks with many guards.
- **Fictional world:** no real places, brands, organisations or people presented as real.
- **Free software and assets only.**
- **Missing fields:** fill them from the game and guides. Ask one blocking question only when the
  answer would change the result; otherwise state the assumption. Substantial unsettled ideas are
  grilled one question at a time ([repository instructions](../../AGENTS.md#working-with-the-user)).
- **Never commit or push** unless the user explicitly asks in that message.

## Spend less usage on each request

- **One task unit per session.** A unit names its stage, files to read, files to write and a "done
  when" check. Do not widen it.
- **Read only what the unit lists,** DESIGN.md by `§n`, other units' code by exported signatures.
- **Stop at approval gates** (feel gate, art approvals, Gate 1) instead of building ahead.
- **Leave the next session cheap:** end by updating WORKLOG.md *Next action* (three lines or fewer),
  the PLAN.md row status and your handoff file.
- **Every plan names a model for each unit** and ends with `Implement with: <model>`, using the
  cheapest that can do the work well:

  | Model | Use for |
  |---|---|
  | Haiku | Mechanical edits from a precise spec: recording decisions, data entries, WORKLOG/handoff updates, renames, running tests and exports |
  | Sonnet | Most BUILD and CHANGE units with a clear spec, WRITE, routine REVIEW |
  | Opus | DESIGN of systems and missions, controls feel, camera, detection and guard AI, hard bugs, performance |

  Blender production and asset sourcing stay with Codex. If a unit is harder than its model can
  manage, stop and say so.

## Templates

```text
BUILD task Pn from PLAN.md.
```

```text
DESIGN [mission / map / guard type / tool / ability / system].
Player experience: [...]. When: [mission or phase]. Must include: [...]. Must preserve: [...].
```

```text
CHANGE the behaviour of [controls, camera, detection, guards, mission...].
When I: [input]. Currently: [...]. I want: [...]. It must still: [...].
Done when: [2-3 concrete examples].
```

```text
REVIEW [one element or change]. Focus on [readability / fairness / controls / performance].
```
