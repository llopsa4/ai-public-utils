# Platform task plan

Written by Claude on 2026-12-10 with the scaffold. Decisions: [DESIGN.md](DESIGN.md). Every open
unit names its model, exact reads, exact writes and a checkable "done when", so each session spends
as little usage as possible. P2–P10 were rewritten by P1 on 2026-12-10 to match the design.

**To continue in a new session:** say `BUILD task Pn from PLAN.md` (or `continue` for handoff
requests). The agent reads WORKLOG.md, both handoff files, this unit's row and only the files it lists.

## Rules for every unit

- Read only the listed files (DESIGN by section). Do not widen the unit; list follow-ups instead.
- Numbers live in `data/`; grey stand-ins until approved art exists.
- Finish with the import and the headless tests (from P2), then update WORKLOG.md *Next action*
  (≤ 3 lines), mark the row `done (date)` here and update your handoff file. No commit or push unless asked.

## Task units (Phase 0: design and first slice)

Rows are in dependency order; within that, easiest first.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| P1 | **Grill and DESIGN:** one question at a time through DESIGN's open list | Opus | DESIGN.md, `../HARDWARE.md` | DESIGN.md, PLAN.md rows P2–P10 | every open item is settled or explicitly deferred; P2–P10 match the decisions | done (2026-12-10) |
| P2 | **Godot project setup:** `project.godot` (4.6.3, Compatibility, GDScript), Windows `export_presets.cfg`, grey main scene, `out/.gdignore`, one headless test | Sonnet | DEVELOPMENT.md, TESTING.md; `../dw/project.godot`, `../dw/export_presets.cfg` as patterns | those files, `src/main.tscn`, `tests/smoke_test.gd` | import, headless test and a Windows export all succeed; the window opens to a grey scene | done (2026-12-10) |
| P3 | **Greybox room and side camera:** one box-built test room, following camera leading in the run direction, stand-in capsule locked to the play plane | Sonnet | DESIGN §1, §11; P2 files | `src/level/*`, `src/camera/*`, `data/camera.json`, a test | the room is framed; the camera leads; the capsule cannot leave the play plane (tested) | done (2026-12-10) |
| P4 | **Movement feel:** run, variable-height jump, coyote time, jump buffer, dodge with i-frames; numbers in `data/` | Opus — controller feel | DESIGN §6, §7; P3 exports | `src/player/*`, `data/player.json`, tests | rules tested headless; **feel gate:** the user plays the room and approves the feel | done (2026-12-10; feel approved) |
| P5 | **Sword combat:** side, up and down strikes, pogo off enemies and spikes, hero health, hit knockback; a training dummy | Opus — combat feel | DESIGN §6, §8 (sword only); P4 exports | `src/combat/*`, `src/player/*`, `data/weapons.json`, tests | hit, pogo, knockback and i-frame rules tested headless; **feel gate:** the user approves hitting the dummy | done 2026-12-10 (feel approved) |
| P6 | **Enemies and spikes:** hollow soldier, carrion bat, shield sentinel (each with a visible telegraph), iron spike pits returning the hero to the last safe ledge | Sonnet | DESIGN §12; P5 exports | `src/enemies/*`, `src/hazards/*`, `data/enemies.json`, tests | each type is placed from data; its behaviour and the spike return are covered by headless tests | done 2026-12-10 |
| P7 | **Shrine and death loop:** shrine rest and respawn, currency drops on death, recovery at the death spot, enemies reset on rest | Sonnet | DESIGN §5; P6 exports | `src/world/*`, `data/world.json`, tests | die → respawn → recover is covered by a headless test with scripted input | done |
| P8 | **Gate Warden and wall jump:** three-attack miniboss; defeat unlocks wall cling and wall jump, saved for the session | Opus — boss and new move | DESIGN §7, §12; P4–P7 exports | `src/enemies/warden*`, `src/player/*`, `data/enemies.json`, `data/player.json`, tests | the boss pattern and the unlock are tested headless; wall jump climbs a test shaft | done 2026-12-10 (played and approved) |
| P9 | **Hero from Quaternius:** a rigged knight with a closed helm; Blender CLI cleanup and GLB export; idle, run, jump, dodge, attack and hurt clips driven by P4–P5 states | Codex | DESIGN §9, §10, art/STYLE.md; `../dw/art/source/quaternius-cass.md` as pattern | `art/source/*`, `art/models/*`, `art/PROVENANCE.md`, `src/player/*` (visual only) | the knight plays the right clip per state at gameplay size; provenance recorded; the user approves the look | done (2026-12-10; visuals approved) |
| P10 | **Castle outskirts slice:** 6–8 connected rooms (Claude lays them out in data), shrine, enemies, spikes, Warden, a wall-jump path back; lighting per §10; frame time measured | Opus — level design | DESIGN §10, §11, §12; P3–P9 exports; `../HARDWARE.md` | `src/level/*`, `data/levels/*`, tests | a headless test plays start → Warden → wall-jump path with scripted input; frame time on the laptop within budget | done 2026-12-10 (greybox rooms with the P9 knight) |
| — | **Gate 1:** the user plays the slice and judges feel and look | user | — | — | verdict recorded in WORKLOG | approved by the user 2026-12-10 (grey boxes) |

Implement with: Opus for P4, P5, P8 and P10; Sonnet for P2, P3, P6 and P7; Codex for P9.

## Task units (Phase 1: front end and saving)

Grilled with the user on 2026-12-10 (DESIGN §13). Ownership: Claude builds the save system, the map
and key rebinding; Codex builds the theme, the settings store with video and audio, the screens and
the export check. Codex keeps P9 (knight) in parallel. Rows are in dependency order; within that,
easiest first.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| P11 | **Menu theme and font:** a Godot Theme (dark translucent panels, pale text, one accent colour for focus) and a free OFL serif font (Cinzel or EB Garamond) | Codex | DESIGN §13; art/STYLE.md | `art/ui/*`, `art/PROVENANCE.md` | the theme loads in a headless test; the font's licence file and a provenance line are in place | done (2026-12-10; menu look approved by the user) |
| P12 | **Settings store:** `user://settings.json` with defaults from `data/settings.json`; applies fullscreen/windowed, resolution, vsync; Master, Music and Effects audio buses with volumes; gameplay flags (hitstop read by `Player`, screen shake stored) | Codex | DESIGN §13; `src/player/player.gd` | `src/ui/settings*.gd`, `data/settings.json`, `default_bus_layout.tres`, `src/player/player.gd` (hitstop flag only), tests | settings round-trip through the file; each video, audio and gameplay value is applied; hitstop off skips the freeze (headless tests) | done 2026-12-10 (built by Claude as a user-assigned exception) |
| P13 | **Save system:** three slot files `user://saves/slot_<n>.json` with a format version; holds what §13 lists; autosave on rest, unlock, boss defeat and quit; continue at the last shrine; `Abilities` and boss state load from the slot; play time counted while unpaused; `--slot n` command-line pick until the menus exist | Opus — save format and triggers | DESIGN §5, §13; `src/world/*`, `src/player/abilities.gd`, `src/enemies/gate_warden.gd`, `src/main.gd` | `src/save/*`, `src/world/*`, `src/player/abilities.gd`, `src/enemies/gate_warden.gd`, `src/main.gd`, tests | headless tests: each trigger writes the slot; reloading restores unlocks, the beaten Warden, last shrine, currency, remains and play time; an older or broken file is refused safely; deleting a slot works | done 2026-12-10 |
| P14 | **Key rebinding:** `Controls` loads overrides from settings; an API that captures the next key or pad button for an action, swaps on conflict and resets to defaults; the settings screen (P16) only calls it | Opus — input edge cases | DESIGN §13; `src/player/controls.gd`, P12 exports | `src/player/controls.gd`, `src/ui/rebind*.gd`, tests | headless tests: a rebind changes the action, survives a restart through the settings file, a conflicting key is swapped, reset restores the defaults; keyboard and pad kept apart | done |
| P15 | **Map:** rooms revealed on entry (into the save, P13); a map view drawing revealed rooms, doors between touching rooms, hero position, shrine, bosses and remains; Tab / pad Back toggles it and it pauses the game | Sonnet | DESIGN §13; `src/level/outskirts.gd`, `src/level/room_camera.gd`, P13 exports | `src/ui/map*.gd`, `src/level/*`, `src/player/controls.gd` (map action), tests | headless tests: entering a room reveals it and the reveal is saved; doors are found between touching rooms; markers sit where their things are | done (2026-12-10) |
| P16 | **Screens:** title over a foggy outskirts view (Start, Settings, Quit); slot select (area, play time, currency or "New game"; delete with confirmation); pause (Resume, Map, Settings, Quit to title with autosave); settings screen for P12 and P14; keyboard and pad navigation; the title becomes the main scene | Codex | DESIGN §13; P11–P15 exports | `src/ui/*`, `project.godot` (main scene), tests | a headless test walks title → slot → game → pause → quit to title with scripted input; every §13 entry is reachable by keyboard and by pad | done 2026-12-10 (built by Claude as a user-assigned exception; `tests/screens_test.gd`) |
| P17 | **Export check:** Windows export from a clean folder; settings and saves land in `%APPDATA%/Platform`; frame time re-measured | Codex | TESTING.md, DEVELOPMENT.md | WORKLOG.md | the export opens to the title, a save survives a restart, frame time is recorded | done 2026-12-10 (built by Claude as a user-assigned exception; numbers in WORKLOG) |
| — | **Gate 2:** the user plays from the title through a save, a restart and a continue | user | — | — | verdict recorded in WORKLOG | done 2026-12-10 (approved by the user) |

Implement with: Opus for P13 and P14; Sonnet for P15; Codex for P11; P12, P16 and P17 were built by Claude at the user's request.

## Task units (Phase 2: polish the first slice)

Grilled with the user on 2026-12-10 (DESIGN §14). Ownership: Claude writes effect, audio and wiring
code; Codex sources CC0 audio, Quaternius models and Poly Haven materials, builds Blender assets and
integrates them. Rows are in dependency order; within that, easiest first. "Approve" rows are the
user's gate: preview images in `out/`, verdict recorded in WORKLOG.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| P18 | **Combat effects:** hit sparks, slash trail, death and rest effects, and screen shake read from `Settings.screen_shake_enabled()` (procedural, no asset files) | Sonnet | DESIGN §6, §10, §13; `src/combat/combat.gd`, `src/combat/sword.gd`, `src/player/player.gd`, `src/world/shrine_loop.gd`, `src/ui/settings.gd` | `src/fx/*`, the four files above (hooks only), `data/fx.json`, `tests/fx_test.gd` | headless tests: a landed strike spawns sparks, a swing spawns its trail, shake moves the camera and is off when the setting is off; the user judges feel by playing | done (feel awaits the user) |
| P19 | **Source sound effects:** CC0 clips for strike, hit, block, hurt, dodge, jump, land, wall cling, enemy telegraph, shrine rest, pickup, death and menu move/confirm, trimmed and normalised | Codex | DESIGN §14; `art/PROVENANCE.md` | `art/audio/sfx/*.ogg`, `art/PROVENANCE.md` | every clip has a provenance line (source, CC0 link, date); the file list covers the events in `data/audio.json` once P20 lands | open |
| P20 | **Sound wiring:** an `Sfx` node plays named events on the Effects bus from game signals (`Combat`, `Player`, `Enemy`, `ShrineLoop`, `Wallet`, menus), numbers in `data/audio.json` | Sonnet | DESIGN §13, §14; P19 file list; `src/combat/*`, `src/player/player.gd`, `src/enemies/enemy.gd`, `src/world/shrine_loop.gd`, `src/ui/menu_screen.gd` | `src/audio/*`, `data/audio.json`, hooks in those files, `tests/audio_test.gd` | headless tests: each event maps to an existing file, plays on the Effects bus, and volume 0 mutes it; heard in the game | open |
| P21 | **Source music:** CC0 loops for the title, the outskirts and the Gate Warden fight | Codex | DESIGN §10, §14; `art/PROVENANCE.md` | `art/audio/music/*.ogg`, `art/PROVENANCE.md` | three seamlessly looping files with provenance lines | open |
| P22 | **Music wiring:** a `Music` node on the Music bus, crossfading between title, outskirts and boss tracks (boss track from the Warden waking until it is defeated or the hero dies) | Sonnet | DESIGN §14; P21 files; `src/main.gd`, `src/ui/title.gd`, `src/enemies/gate_warden.gd`, `src/world/shrine_loop.gd` | `src/audio/music.gd`, `data/audio.json`, hooks in those files, `tests/music_test.gd` | headless tests: the right track per situation, crossfade ends with one track audible, music volume 0 mutes it; heard in the game | open |
| P23 | **Level look preview:** Poly Haven CC0 materials on the slice's boxes plus 4–6 kit pieces (rampart crenel, arch, pillar, gate, banner pole, rubble) in Blender; preview images of three rooms | Codex | DESIGN §10, §12, §14; `art/STYLE.md`; `src/level/test_room.gd`, `src/level/outskirts.gd`, `data/levels/outskirts.json` | `art/models/level/*.glb`, `art/source/*`, `art/PROVENANCE.md`, `out/p23-level/*.png` | previews exist and keep the §10 look; every asset has a provenance line | open |
| — | **Approve level look:** the user reviews the P23 previews | user | — | — | verdict recorded in WORKLOG | open |
| P24 | **Install level look:** materials and kit pieces placed from `data/levels/outskirts.json` with collision unchanged; rim and shrine lighting kept | Codex | approved P23 files; `src/level/outskirts.gd`, `data/levels/outskirts.json`, `tests/slice_test.gd` | `src/level/*`, `data/levels/outskirts.json`, WORKLOG.md | all existing suites pass; the exported slice's frame time is within the §10 budget | open |
| P25 | **Enemy and boss previews:** hollow soldier, carrion bat, shield sentinel and Gate Warden models with idle, move, telegraph, attack, hurt and death clips (Quaternius base, Blender edits); turntable and pose preview images | Codex | DESIGN §10, §12, §14; `art/STYLE.md`; `data/enemies.json`; `src/enemies/*.gd` (clip names only) | `art/models/enemies/*.glb`, `art/source/*`, `art/PROVENANCE.md`, `out/p25-enemies/*.png` | previews exist for all four with every clip; triangle counts logged in `art/source`; provenance lines | open |
| — | **Approve enemy models:** the user reviews the P25 previews | user | — | — | verdict recorded in WORKLOG | open |
| P26 | **Install enemy models:** a view script per enemy drives clips from the existing states and telegraphs (as `knight_view.gd` does for the hero); hurtboxes and timings unchanged; rim light | Sonnet | approved P25 files; `src/enemies/*.gd`, `src/player/knight_view.gd`, `data/enemies.json` | `src/enemies/*`, `tests/enemy_view_test.gd` | headless tests: each state plays its clip, telegraphs stay visible, existing enemy, warden and slice suites pass | open |
| P27 | **Polish check:** Windows export from a clean folder, frame time re-measured at 1280×720 and 1920×1080 fullscreen, provenance complete | Codex | TESTING.md, DEVELOPMENT.md | WORKLOG.md, `art/PROVENANCE.md` | p95 within the 11 ms aim at both sizes; every outside asset has a provenance line | open |
| — | **Gate 3:** the user plays the polished slice from the title to the Gate Warden and the wall-jump route | user | — | — | verdict recorded in WORKLOG | open |

Implement with: Sonnet for P18, P20, P22 and P26; Codex for P19, P21, P23, P24, P25 and P27.
