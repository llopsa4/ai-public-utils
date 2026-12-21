# Codex studio handoff

## Working on

- Installed the newest available Windows builds for all 12 Game Library entries on this PC on 2026-12-21. Repackaged the existing 1714 map-HUD playtest, Dead Woods 3D DW3G, Downlink D45, Platform P27 and Red Earth S15 as local 0.1.1 packages. Installed Camp Fire 1.0.0, Dead Woods 1.0.0, Turtle Tactics 1.0.0, Kota 1.0.3 and Last Perimeter 1.0.0. The Rift 1.0.2 and High Ground 0.1.1 were already active. Used the launcher's staging and activation logic and verified that all 12 Play buttons open their game windows. D45 continues to use its own Phase 5 save profile. Installation and checks stayed local, with scripts under `tools/releases/out/local-library-install/`.
- Added a controller icon to the Game Library executable, WPF window and Start menu shortcut on `v3` at `821a3a55`. Republished the local 1.3.0 executable with native library self-extraction and verified the Start menu shortcut opens it. Changes are uncommitted and claims are released.
- High Ground launcher onboarding completed locally on `v3` at `821a3a55`. Added `high-ground` to `tools/releases/catalog.json` and updated the High Ground changelog and worklog. Packaged the HG7 Windows export as `high-ground-v0.1.0` and built `launcher-v1.3.0`. The release fixture passed, and the Start menu Game Library shortcut opened the updated launcher and its High Ground Play button opened the game window. Claims released. Changes are uncommitted. No GitHub releases or Pages output changed.
- None. W11 and W12 completed by Codex on 2026-12-09 on `v3` at `88ddd387`. Claims released. The roadmap, launcher and packaging changes remain in the working tree.

## W01 review

- The embedded catalog contains six unique IDs: `the-rift`, `camp-fire`, `dead-woods`, `turtle-tactics`, `kota` and `last-perimeter`. Discovery uses `<id>-v<major.minor.patch>` and `launcher-v<major.minor.patch>`. The ZIP and manifest agree on the ID, version, architecture, root executable, byte size and SHA-256.
- Electron sets its profile to `%LOCALAPPDATA%/Game Library/Saves/<id>`. The launcher installs binaries under `%LOCALAPPDATA%/Game Library/Packages/<id>/<version>`.
- `dotnet build launcher` passed with zero warnings and errors. `dotnet run --project tools/releases/tests` passed release selection, staging, recovery and uninstall checks. `dotnet run --no-build --project tools/releases/tests -- <package-folder>` validated and installed all eight existing candidates in temporary folders, including two Kota versions and the launcher.
- Audited ZIP entry names and the seven game ASAR inventories. The ASAR bytes inspected match those in the ZIPs. The inventories contained no memory, private narrative, or art-master paths. The five Vite builds disable automatic public-directory copying. Kota's current input has 39 tracked files and zero ignored or other untracked files.
- W01a tracks an input-selection defect. Kota recursively copies the working-tree runtime directory even though the release guide specifies the tracked subtree. W01b tracks a version mismatch. The packager accepts `2147483648.0.0` and the launcher's version parser rejects it. Both fixes are queued ahead of W02.
- Artifacts reviewed in `tools/releases/out/`. Windows UI and live downloads are covered by later units. See the W01a results below.

## W01a Kota package inputs

- Static runtime packaging now uses Git's tracked paths and copies the working-tree bytes for regular files. The release guide explains how to include newly added runtime files.
- A disposable Git fixture packaged a tracked file with working-tree edits and excluded an ignored file and an untracked file. The real Kota 1.0.2 candidate contains exactly the 39 tracked runtime files.
- Built with `node tools/releases/package.mjs kota 1.0.2`. `dotnet run --project tools/releases/tests -- tools/releases/out/kota-v1.0.2` installed the ZIP successfully. `node tools/releases/tests/desktop-smoke.mjs tools/releases/out/kota-v1.0.2` passed two offline launches and checked storage persistence.
- Candidate is local at `tools/releases/out/kota-v1.0.2/`.

## W01b release version limits

- The packager rejects major, minor or patch components above the launcher's signed 32-bit limit before creating the release output. The launcher fixture checks selection of the maximum supported game tag and a valid launcher tag alongside overflowing tags.
- `dotnet run --project tools/releases/tests` passed. A disposable prebuilt fixture verified that overflows in each component and a long numeric component produced no output directory. Version `1.0.2` and `2147483647.2147483647.2147483647` each produced a ZIP and matching manifest version.


## W02 Windows launcher acceptance

- On `v3` at `88ddd387`, Windows UI Automation drove the WPF launcher using a clean disposable profile and a loopback feed for synthetic The Rift and Kota releases. Temporary test builds changed the transport, profile and mutex and logged errors. Launcher sources in the checkout needed no changes.
- **Install and progress passed.** The clean profile had no packages until Install was clicked. The Rift 1.0.0 installed without installing Kota. Both rows showed available and installed versions, and the download exposed percentages.
- **Independent updates and deferred activation passed.** Kota moved from 2.0.0 to 2.1.0 while The Rift 1.1.0 was staged and its running 1.0.0 remained current. The Rift switched to 1.1.0 after the game exited.
- **Offline play passed.** A cold launcher start with the feed connection dropped still launched the installed 1.1.0 executable.
- **Uninstall passed.** Confirming uninstall removed The Rift packages, preserved its save file with both recorded launches, and left Kota installed.
- **Recovery passed.** A truncated transfer and a same-length corrupt ZIP each preserved The Rift 1.0.0 and cleaned temporary files. Retry with the valid ZIP activated 1.1.0.
- **Launcher self-update passed.** Update launcher staged the fixture 1.0.1, exited 1.0.0, replaced the executable in place, and restarted. The restarted executable matched the update payload byte for byte, and both installs remained active.
- Ran `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/releases/out/w02/verify.ps1`. The local transcript is `tools/releases/out/w02/verification.txt`. Live GitHub delivery is outside this synthetic run.
- Verified `tools/releases/out/launcher-v1.0.0/win-x64.zip` with `dotnet run --project tools/releases/tests -- tools/releases/out/launcher-v1.0.0`. The packaged executable matched a fresh unmodified Windows x64 1.0.0 publish. ZIP SHA-256 `9b78be426bb47f6869c1298536845c45ecc0f68ef6d2996330d5309507ddba4d`. Test releases and the candidate stayed local.

## W03 The Rift startup

- Built `tools/releases/out/the-rift-v1.0.1/win-x64.zip` with `node tools/releases/package.mjs the-rift 1.0.1`. ZIP SHA-256 `f65f3e87144775412489c9245912eb6fcd9102c6ce07ba44bad6319c23c5caa7`.
- The extracted game opened with the renderer offline. The Windows launcher fixture installed the same ZIP into a disposable profile and launched the game with the local feed unavailable. The library had one Rift entry and the package had one executable. The install fixture, desktop smoke and all 251 fast Adventure tests passed.
- The additional run used the game's debug jump to reach Chapter 2. Equipment art loaded, the workshop cage opened, the Tempered Flow fight was won and the game returned to the workshop and autosaved. Launcher self-update from 1.0.0 to 1.0.1 completed. The resumed game window closed before Continue could be verified. The user scoped acceptance to startup.
- Local evidence is in `tools/releases/out/w03/verification.txt`. The next eligible launcher rollout task is W04.

## W11 Kota Windows startup

- Applied the outstanding K3 controls and HUD changes to `games/kota/game/`. The Windows HUD now shows separate Dash and Ability cooldown chips, scales with the viewport, and keeps hints above the controls. Settings supports Escape and pauses on blur. Mouse drags leave the touch stick hidden, desktop Settings keeps Fullscreen and omits the handedness option, and menu actions have hover and keyboard-focus styling.
- Built `tools/releases/out/kota-v1.0.3/win-x64.zip` with `node tools/releases/package.mjs kota 1.0.3`. SHA-256 `e846db71765d7331950328ef5f2eb1ea8242fa35b60573456dd112e9eee4d60a`. The .NET release fixture validated and installed the ZIP.
- `node tools/releases/out/w11/verify.mjs tools/releases/out/kota-v1.0.3 tools/releases/out/w11` confirmed an offline camp launch, desktop labels in a run, both cooldowns responding to key presses, mouse filtering, Esc, the blur handler, fullscreen, and HUD scaling at 1280×720 and 1920×1080 CSS viewports. Captures and transcript are in `tools/releases/out/w11/`. The browser touch check in that folder passed for touch buttons, floating stick input, touch hints and the handedness option.
- The shared desktop smoke check passed two offline launches, generic storage persistence and no page errors. The shop playthrough and actual camp save progression were outside the scoped startup check.

## W12 Last Perimeter Windows startup

- Reused `tools/releases/out/last-perimeter-v1.0.0/win-x64.zip`. SHA-256 `9c87b7b42174758d8fca9dba15a1f7c2cde59ef52ff455d900f1980340608d8c` matches the manifest. The .NET release fixture validated and installed it. No game runtime changes were needed.
- `node tools/releases/out/w11/verify.mjs tools/releases/out/last-perimeter-v1.0.0 tools/releases/out/w12` opened a fresh extraction offline to the Day 1 map, with the build menu, resources and clock visible. Capture and transcript are in `tools/releases/out/w12/`. The shared desktop smoke check passed two offline launches, generic storage persistence and no page errors.
- Last Perimeter's 115 unit tests and typecheck passed. No browser end-to-end suite or interactive benchmark was run.

W13 is eligible with W11 and W12 complete.

## W15 The Rift public Windows release

- Published [The Rift: Ashlands 1.0.2](https://github.com/llopsa4/ai-public-utils/releases/tag/the-rift-v1.0.2) on 2026-12-09. The tag targets `9a1dc6108136940d2e9914d9fc384eb53389501c`, already on remote `v3`. Both release source trees matched for runtime and packaging. Created the tag through GitHub Releases. No branch push or Pages deployment.
- Built `tools/releases/out/the-rift-v1.0.2/win-x64.zip` from the committed runtime and packaging inputs. `npm run test:all` passed (299 tests and typecheck). The release fixture installed the package and the desktop smoke check passed two offline launches with storage persistence.
- The stable GitHub release exposes `win-x64.zip`, `manifest.json` and `cover.png`. The ZIP SHA-256 is `724ec6b79cd2d939b270aed25ab60e8ee82067baeef01041fd321a3f3ee9e463`. The cover reuses the already published Ironhaven title courtyard and the notes link to its provenance. Game Library 1.0.0 remains the repository's Latest release.
- Downloaded and checked the public launcher anonymously. With an initially absent Windows Game Library profile, the launcher listed the Rift from GitHub, installed it on request and launched it via Play. A separate offline run of the installed executable with an isolated game profile reached the title menu without page errors. Scripts, transcripts and the capture are in `tools/releases/out/w15/`. The verified install remains in the ordinary local Game Library.
- W16 is eligible for The Rift and its standalone Kiln Courier entry once the user authorizes the Pages cutover. The other five W15 titles remain pending.

## W16 The Rift Pages cutover

- Local preparation complete on 2026-12-09. `tools/releases/pages-retired.json` contains only `the-rift`, which also covers standalone Kiln Courier. The generated landing pages link to the public Game Library release listing.
- Verified a snapshot of remote `main` at `88ddd387f1f16d77b4cb62825d5b9a85057ae8ea` with exactly four Pages files overlaid: `.github/workflows/pages.yml`, `tools/releases/pages.mjs`, `tools/releases/catalog.json` and `tools/releases/pages-retired.json`. This is the intended deploy diff. It avoids bringing unrelated `v3` changes to the site.
- Local preview at `tools/releases/out/w16/site/` omits both retired builds and preserves 323 other published files byte for byte. Chromium passed the launcher link on the two legacy routes and their explicit index paths, the games hub, five remaining browser games, the Catalan calendar setup and the tree password gate. No personal data was entered.
- GitHub Pages still reports branch publishing from `main` at the repository root. Deployment is pending explicit authorization to commit and push to `main` and switch Pages to GitHub Actions. Claims released.

## W17 Godot Windows export

- Installed the official Godot 4.6.3 Standard export templates under `%APPDATA%/Godot/export_templates/4.6.3.stable/`. The TPZ matched GitHub's published SHA-256 `3fbe2c0e2dec9d537ab9ec97bcf8da91dcf23357fc51f67092dd068d839290a8`. The installed WinGet editor reports `4.6.3.stable.official.7d41c59c4`.
- Ran the Compatibility fixture from `tools/releases/tests/godot-export/` in a scratch copy. Headless release export produced an AMD64 PE executable and a separate PCK. Packed them through `package.mjs camp-fire 0.0.0 --runtime` and passed the .NET launcher install fixture. The fresh ZIP extraction rendered its title with Godot Compatibility / OpenGL 3.3 on the EliteBook 840 G5's Intel UHD Graphics 620.
- Local fixture package: `tools/releases/out/camp-fire-v0.0.0/`, test-only ID/version pairing. Capture and command output: `tools/releases/out/w17/export.png` and `verification.txt`. The runbook's **Godot Windows export** section has the procedure for W20. Neither game runtime nor public releases changed. Claims released.

## W18 Mixamo and Blender workflow

- Downloaded Mixamo's **Lifting Object** on the default library character as binary FBX, without skin, at 30 FPS with no keyframe reduction. The local FBX SHA-256 is `151b69bbede91ee5e85c7de4e19ed621af9f9b94ae74f23e1e309cc248c9702e`. Adobe's FAQ and licensing notes are linked in the runbook. No Camp Fire model was uploaded.
- Blender 5.1.2 imported all 346 frames and baked 15 mapped bones onto the Camp Fire `Human rig` in a scratch copy of the approved villager. EEVEE stalled during the preview, so the render used Cycles CPU with the existing isometric camera and lighting. Twelve sampled southwest frames passed the transparency, dimensions and non-clipping checks at 96×80. This is a motion test with no carried prop or production foot-contact pass.
- The [runbook](../../tools/releases/README.md#mixamo-motion-in-blender) records the source, sign-in, retarget and render commands. The local frame sheet, GIF, editable scratch scene and evidence are under `tools/releases/out/w18/`. Installed art and game runtime are untouched. W19 now has both prerequisites. Claims released.

## W19 Blender and Godot MCP evaluation

- Used the pinned Blender MCP 2.5.2 server and add-on reporting 2.3, both from commit `7bb410676253997ff174edc08a460f7e49baeeea`. The add-on source matched the pin after normalizing line endings. On a disposable copy of the Camp Fire rig, Codex rotated the right upper arm by 30° and Claude Code 2.1.340 rotated the left by 35°. Each produced a distinct 192×160 PNG from the isometric game camera. Render files, Claude tool result and saved scratch scene are under `tools/releases/out/w19/`.
- Codex scene inspection and Blender execution worked with safe mode on. The status tool failed to import `blender_mcp.config`. Claude Code's first one-shot call started before tool discovery completed. It passed with blocking MCP startup and a 30-second connection window. The disposable Blender process was closed after saving evidence.
- The pinned Godot bridge 0.1.1 and the Godot 4.6.3 CLI each saved a `SpawnPoint` Marker2D in a separate copy of the fixture. A headless reload verified both. The bridge avoids a custom helper for interactive scene edits but emitted text-server RID leak diagnostics. Use the CLI for repeatable checks and exports.
- The [runbook](../../tools/releases/README.md#workstation-and-editor-tools) records client versions, paths, account requirements and removal commands. Local editor tools needed no account, and the Claude Code session reused its existing sign-in. No client configuration changes were needed. W20 now has all prerequisites.

## W20 Clean-checkout reproducibility review

- Started from a clean local clone of `v3` at `68f39eb68b54750eece072703ff7ed849eaab306`. Applied only the working-tree runbook and the four uncommitted W17 fixture source files to that clone. Used the workstation's installed tools and templates, with fresh project dependencies from both documented `npm ci` commands. The clone, logs and output are under `tools/releases/out/w20/`.
- The documented `kota 0.0.0` packager run produced a Windows x64 ZIP and matching manifest. The .NET fixture validated and installed it, and the Electron smoke check passed two offline launches with storage across restarts. The Godot commands imported, rendered and exported the Compatibility fixture with 4.6.3. The native ZIP passed the .NET package fixture and rendered from a fresh extraction using the EliteBook's Intel UHD Graphics 620.
- Revised the runbook to make clean dependency installation, catalog onboarding, draft review, anonymous checksum verification, withdrawal and recovery concrete. Cross-checked the GitHub CLI flags and both client MCP removal commands using local help. Public operations were reviewed against W14/W15 evidence, without republishing, withdrawing or changing client settings. Claims released.

## Awaiting the user

- None.

## Requests for Claude

- **Studio roadmap handoff (updated 2026-12-09, open).** The user assigned the remaining Windows game library tasks to Claude, with W11 and W12 reassigned to and completed by Codex. Start with **W13, Claude Sonnet**. In the [studio roadmap](../STUDIO-ROADMAP.md), each open row gives its model, dependencies, exact reads, deliverable and acceptance check. Take one eligible task per session and record evidence in `games/studio-handoff/from-claude.md`.
- **Sonnet:** W13, W14, W15, W16, W17, W18, W19 and W20. W19 has an existing pinned Blender MCP setup in Claude's handoff.
- For game verification, confirm the Windows candidate opens offline and reuse evidence for the same package. Playthroughs, save reloads, resolution checks and the Last Perimeter benchmark are outside startup acceptance. Deliver the planned engine comparisons where they are the task itself. Camp Fire save work stays parked.
- Continue in the dirty `v3` checkout. Preserve existing work and claim exact files before editing. Publishing, commits, pushes and rebuilding tracked published output each require explicit user authorization under the repository guides. Local verification can proceed while public steps wait for approval.

## Taken from Claude

- None.
