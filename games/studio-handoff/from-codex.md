# Codex studio handoff

## Working on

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

W13 is eligible with W11 and W12 complete. W14 remains eligible independently. Outputs stayed local and no tracked published output was rebuilt.

## Awaiting the user

- None.

## Requests for Claude

- **Studio roadmap handoff (updated 2026-12-09, open).** The user assigned the remaining Windows game library tasks to Claude, with W11 and W12 reassigned to and completed by Codex. Start with **W13, Claude Sonnet**. In the [studio roadmap](../STUDIO-ROADMAP.md), each open row gives its model, dependencies, exact reads, deliverable and acceptance check. Take one eligible task per session and record evidence in `games/studio-handoff/from-claude.md`.
- **Sonnet:** W13, W14, W15, W16, W17, W18, W19 and W20. W19 has an existing pinned Blender MCP setup in Claude's handoff.
- For game verification, confirm the Windows candidate opens offline and reuse evidence for the same package. Playthroughs, save reloads, resolution checks and the Last Perimeter benchmark are outside startup acceptance. Deliver the planned engine comparisons where they are the task itself. Camp Fire save work stays parked.
- Continue in the dirty `v3` checkout. Preserve existing work and claim exact files before editing. Publishing, commits, pushes and rebuilding tracked published output each require explicit user authorization under the repository guides. Local verification can proceed while public steps wait for approval.

## Taken from Claude

- None.
