# Windows packaging and publication

## Build and verify from a clean checkout

Run the commands below from the repository root in PowerShell with Node, npm and the .NET 10 SDK.
Use Windows `tar.exe`. Git Bash can resolve GNU tar, which mishandles the packager's Windows paths.

```powershell
npm ci --prefix tools/releases
npm ci --prefix games/adventure
node tools/releases/package.mjs kota 0.0.0
dotnet run --project tools/releases/tests -- tools/releases/out/kota-v0.0.0
node tools/releases/tests/desktop-smoke.mjs tools/releases/out/kota-v0.0.0
```

Kota uses Git-tracked runtime files under `games/kota/game/`. The second `npm ci` installs
the Playwright dependency used by the Electron smoke check. For a Vite game, also install that
game's dependencies, then run the packager with its catalog ID and an unused semantic version.
Pass an approved cover PNG as the optional final argument. To build the launcher, pass
`launcher` as the ID. For Godot titles, use the Windows export procedure below.

The output folder contains `manifest.json`, `win-x64.zip` and the optional `cover.png`.
The .NET fixture validates and installs the ZIP in a temporary directory. The Electron smoke
check opens a fresh extraction offline twice and checks storage across restarts. Keep the
`0.0.0` example local, and pick a fresh fixture version if that output already exists.
Follow the [roadmap](../../games/STUDIO-ROADMAP.md) for each game's remaining release checks.

## Onboard and publish a title

1. Add a unique, stable ID, display title and game folder to `catalog.json`. Use `entry: "dist"`
   for Vite output or `entry: "game"` for a tracked static runtime. For a native Godot export,
   pass `--runtime` and the directory containing the exported executable. Document the offline
   startup check and stable save location. Release a new launcher version to deliver its updated
   embedded catalog.
2. Verify a new ZIP and manifest from the exact source commit you intend to tag. Prepare the
   release notes and approved cover, if available.
3. Follow the [repository authorization rules](../../AGENTS.md). With publication authorized,
   sign into GitHub CLI as a repository maintainer. Use `<catalog-id>-v<version>` for `TAG`, or
   `launcher-v<version>` for the launcher. Supply the full source commit SHA already on GitHub.
   Keep the original asset names `win-x64.zip` and `manifest.json`, with optional `cover.png`.
4. Verify the draft's target and assets before publishing. The example leaves the launcher as
   the repository's Latest release when publishing a game. Verify the public asset download and
   checksum without credentials, then install in a clean launcher profile and confirm the game
   opens offline.

```text
gh release create TAG --target SHA --draft --notes-file NOTES ZIP MANIFEST
gh release view TAG --json isDraft,targetCommitish,assets
gh release edit TAG --draft=false --latest=false
```

In an empty verification folder, download both assets as an anonymous client and compare the
ZIP hash with the manifest. Set `$tag` to the release tag you just published.

```powershell
$releaseUrl = "https://github.com/llopsa4/ai-public-utils/releases/download/$tag"
curl.exe -fsSL "$releaseUrl/manifest.json" -o manifest.json
curl.exe -fsSL "$releaseUrl/win-x64.zip" -o win-x64.zip
$manifest = Get-Content manifest.json -Raw | ConvertFrom-Json
if ((Get-FileHash win-x64.zip).Hash -ne $manifest.sha256) { throw 'Release ZIP hash mismatch' }
```

## Recover or withdraw a release

- After a failed first download, click **Install** again. For a failed update, use **Retry update**.
  The launcher verifies size and SHA-256 before activation and keeps the previous installation
  through an interrupted or corrupt download. Close the running game to activate a staged update.
- To remove a broken release from launcher discovery, mark that release as a prerelease on
  GitHub with authorization. Publish a corrected package at a higher version for people who
  already installed the broken one. The launcher skips prereleases and does not downgrade.
- Use the launcher's **Uninstall** action to remove a game and retain its saves. The .NET fixtures
  exercise interrupted downloads, retry, and uninstall with saves retained.

## Retire a browser edition

Build the candidate Pages artifact with `node tools/releases/pages.mjs <new-output-path>`.
After a public launcher install has passed, add that game's ID to `pages-retired.json` and verify
its old URLs, the remaining browser games, the calendar and the tree in the candidate artifact.
Switch Pages to GitHub Actions and deploy from `main` only with the explicit authorization
required by the repository.

## Godot Windows export

The EliteBook uses the WinGet **Godot 4.6.3 Standard** console executable
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.3-stable_win64_console.exe`.
Resolve it on PATH and check that `--version` reports `4.6.3.stable.official.7d41c59c4`.
Install the matching [4.6.3 Standard export templates](https://godotengine.org/download/archive/4.6.3-stable/)
in **Editor → Manage Export Templates**. The Windows x64 release template is
`%APPDATA%\Godot\export_templates\4.6.3.stable\windows_release_x86_64.exe`.

Run this from the repository root in PowerShell. Use a fresh scratch directory and keep
captures and logs outside the export directory. The fixture uses a Windows Desktop x64
release preset and the Compatibility renderer.

```powershell
$godotExe = (Get-Command Godot_v4.6.3-stable_win64_console.exe).Source
& $godotExe --version
New-Item -ItemType Directory -Force tools/releases/out | Out-Null
$scratch = New-Item -ItemType Directory "tools/releases/out/godot-export-$(Get-Date -Format yyyyMMdd-HHmmss)"
$project = Join-Path $scratch.FullName 'project'
$export = New-Item -ItemType Directory (Join-Path $scratch.FullName 'export')
$fixtureExe = Join-Path $export.FullName 'godot-export-fixture.exe'
Copy-Item -Recurse tools/releases/tests/godot-export $project

& $godotExe --headless --path $project --editor --import
& $godotExe --path $project -- (Join-Path $scratch.FullName 'source.png')
& $godotExe --headless --path $project --export-release 'Windows Desktop' $fixtureExe
$fixture = Start-Process -FilePath $fixtureExe -WorkingDirectory $export.FullName -Wait -PassThru `
    -ArgumentList ('--log-file "{0}" -- "{1}"' -f (Join-Path $scratch.FullName 'export.log'), (Join-Path $scratch.FullName 'export.png'))
if ($fixture.ExitCode -ne 0) { throw "Godot export fixture exited with code $($fixture.ExitCode)" }
```

Check `export.png` for the fixture label and `export.log` for the Compatibility renderer and
the graphics adapter. Omit the arguments after the executable to open the scene interactively.
To exercise the package contract with this fixture, use a test-only version under an existing
catalog ID. For example, from the same PowerShell session:

```powershell
node tools/releases/package.mjs camp-fire 0.0.0 --runtime $export.FullName godot-export-fixture.exe
dotnet run --project tools/releases/tests -- tools/releases/out/camp-fire-v0.0.0
```

Use an unused fixture version on a repeat run. Keep fixture packages local.

For an actual title, export the game to an empty directory and include its EXE, PCK if separate,
and any required runtime dependencies. Use a stable, title-specific custom `user://` directory
via `application/config/use_custom_user_dir` and `application/config/custom_user_dir_name`.
On Windows this lives under `%APPDATA%` by default. Keep the name fixed across releases and
handle any migration from an older runtime separately.

```text
node tools/releases/package.mjs <catalog-id> <version> --runtime <export-folder> <game.exe>
dotnet run --project tools/releases/tests -- tools/releases/out/<catalog-id>-v<version>
```

The packager places the executable at the ZIP root alongside the other exported runtime
files and emits the same `manifest.json` used for Electron titles. The release fixture validates
the manifest and installs the ZIP into a temporary location. For Godot startup verification,
launch the extracted native executable and check its landing screen.

## Godot .NET (C# projects, Camp Fire)

Camp Fire's Godot build is C# (GP1b, 2026-12-09), so it uses the **Mono** editor and export templates, not the
Standard ones above; both stay installed side by side.

- **Editor.** `winget install GodotEngine.GodotEngine.Mono --version 4.6.3 --exact` (pinned: WinGet's latest is newer).
  Use the full path of
  `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine.Mono_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64_console.exe`;
  `--version` reports `4.6.3.stable.mono.official.7d41c59c4`. It runs on the installed .NET runtime (10.0.6 here).
- **Templates.** Download `Godot_v4.6.3-stable_mono_export_templates.tpz` (1.1 GB) from the
  [4.6.3 release](https://github.com/godotengine/godot/releases/tag/4.6.3-stable), compare its SHA-512 with the release's
  `SHA512-SUMS.txt` (`6756c4c4...5168`, matched), copy it to `.zip`, extract it and copy the `templates` folder's contents to
  `%APPDATA%\Godot\export_templates\4.6.3.stable.mono\` (its `version.txt` reads `4.6.3.stable.mono`).
- **Project files a C# export needs.** `<Name>.csproj` (`Godot.NET.Sdk/4.6.3`, `net8.0`, `EnableDynamicLoading`), a
  `[dotnet] project/assembly_name` entry in `project.godot`, and a **classic `.sln`**: without one the export stops with
  "`res://X.cs is a C# file but no solution file exists`". .NET 10's `dotnet new sln` writes `.slnx`, so use
  `dotnet new sln --format sln -n <Name>` and `dotnet sln <Name>.sln add <Name>.csproj`.
- **Building and running.** `dotnet build godot/CampFire.sln` before any headless run (Godot loads
  `.godot/mono/temp/bin/Debug/CampFire.dll`). `--script res://x.cs` does **not** work for C# (the assembly is not loaded yet);
  run a scene with a `Node` script instead, as `godot/tools/BenchSim.tscn`. Keep `<Optimize>true</Optimize>` in the csproj:
  the Debug build the editor and the command line use is otherwise 2-9x slower on the sim.
- **Export check (2026-12-09).** The W17 fixture rebuilt as a C# copy (`.csproj`, `.sln`, `Main.cs` in place of `main.gd`)
  exports with `--headless --path . --export-release "Windows Desktop" <exe>` (the first export runs `dotnet publish` and fetches
  the net8.0 runtime pack from NuGet, so it needs the network and takes a few minutes). The result is **self-contained**:
  the EXE and PCK plus `data_<AssemblyName>_windows_x86_64/` (189 files, 177 MB, the bundled .NET 8.0.26 runtime), so players
  need no .NET install. `package.mjs camp-fire 0.0.7 --runtime <export> export-fixture.exe` gave a 70.8 MB ZIP; its fresh
  extraction launched, reported `gl_compatibility` on the Intel UHD 620 and `.NET 8.0.26`, and saved the capture. Trimming the
  size is GP20's job.

## Mixamo motion in Blender

1. Sign in to [Mixamo](https://www.mixamo.com/) with an Adobe ID and use the default
   library character. In **Animations**, search for `lifting` and select **Lifting Object**
   (a two-handed heavy lift). In **Download**, choose **FBX Binary**, **Without Skin**,
   **30 FPS**, and **no keyframe reduction**. Keep the FBX in local scratch storage.
2. Open a scratch copy of Camp Fire's locally installed `art/source/person_man.blend`
   in Blender 5.1.2. Import the FBX with animation enabled. The FBX supplies the source armature
   and action. The existing `Human rig` still drives the Camp Fire mesh, materials and weights.
3. Map Mixamo's Hips, Spine, Head, arms, forearms, hands, upper legs, legs and feet to the
   15 corresponding Camp Fire bones. Align the two rigs' body axes and rest bone directions
   before transferring the sampled rotations. Bake them to a new action in the target rig's
   parent spaces. Keep horizontal root motion at the cell anchor, scale vertical movement by
   leg length and disable the existing wrist and foot constraints for the scratch test.
4. Use the existing `art/source/render.py` isometric camera and lighting. For the dry run,
   render one facing with Cycles on the CPU to transparent PNG at 384×320. Downsample to
   the 192×160 art cell and inspect the frames in a 96×80 gameplay cell. Check the joint
   motion, transparent bounds and anchor before adding props, facing coverage and separate game layers.

The W18 reproduction uses the local scratch scripts and the downloaded FBX. Run from the
repository root:

```powershell
blender -b games/survival/art/source/person_man.blend --python-exit-code 1 `
    -P tools/releases/out/w18/retarget.py -- "tools/releases/out/w18/Lifting Object.fbx" tools/releases/out/w18/render
blender -b tools/releases/out/w18/render/lifting-retarget.blend --python-exit-code 1 `
    -P tools/releases/out/w18/render_baked.py -- tools/releases/out/w18/render
python tools/releases/out/w18/preview.py
```

Adobe lists royalty-free use of Mixamo motion in games. Keep the raw FBX and editable
retarget local. Use the [Camp Fire art approval workflow](../../games/survival/art/PIPELINE.md)
before delivering or installing production frames. [Adobe Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)
· [Adobe licensing FAQ](https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400)

## Workstation and editor tools

- **Current baseline.** .NET SDK 10.0.202, Blender 5.1.2, Godot 4.6.3, Node 24, Git,
  Git LFS, Python and uv. Use the repository toolchain before adding software.

### Blender MCP

- Blender 5.1.2 runs from `C:\Program Files\Blender Foundation\Blender 5.1\blender.exe`.
  Codex and Claude Code use server 2.5.2 from commit
  `7bb410676253997ff174edc08a460f7e49baeeea`. The add-on from the same commit reports 2.3.
  Run it on `127.0.0.1:9876` and keep `BLENDER_MCP_SAFE_MODE=1`,
  `BLENDER_MCP_DISABLE_TELEMETRY=1` and `DISABLE_TELEMETRY=1` in the server environment.
  Leave the add-on’s opt-in data collection off. [Upstream setup](https://github.com/ahujasid/mcp-for-blender)
- Start Blender with a disposable scene and wait for the local add-on socket before calling tools.
  The pinned command is `uvx --from git+https://github.com/ahujasid/mcp-for-blender@7bb410676253997ff174edc08a460f7e49baeeea mcp-for-blender`.
  The installed add-on is `%APPDATA%\Blender Foundation\Blender\5.1\scripts\addons\addon.py`.
- Codex and Claude Code 2.1.340 each changed an upper-arm pose and rendered a 192×160 PNG from
  the Camp Fire isometric camera using Cycles CPU. On Codex, `get_addon_status` returned a
  missing `blender_mcp.config` error, while scene inspection, execution, rendering and saving
  worked. For a one-shot Claude Code check, start it with
  `MCP_CONNECTION_NONBLOCKING=0` and `MCP_CONNECT_TIMEOUT_MS=30000` so tool discovery can finish.
  The local Blender operation needed no account or generation key. Claude Code was already signed in.
  [Claude Code MCP environment settings](https://code.claude.com/docs/en/env-vars)
- To remove the integration, run `codex mcp remove blender` and
  `claude mcp remove blender --scope local` from this checkout, then disable the add-on in
  Blender Preferences. The previous add-on is backed up as `addon.py.v1.2.bak` beside `addon.py`.

### Godot MCP

- Codex runs `cmd /c npx -y @coding-solo/godot-mcp@0.1.1` with `GODOT_PATH` set to the
  Godot 4.6.3 console executable above. Claude Code lists its existing user-scope Godot MCP as
  connected. That registration uses an unpinned npm command. The scene edit was tested through
  Codex. [Upstream setup](https://github.com/Coding-Solo/godot-mcp)
- On disposable copies of the export fixture, both the Codex bridge and a headless GDScript
  command added a `Marker2D` named `SpawnPoint` and saved it in `main.tscn`. A separate
  headless reload verified both files. The bridge reported text-server RID leaks on exit. Use it
  for interactive scene edits where it saves a helper script, and keep the CLI for repeatable
  verification and exports. The local scene edit needed no account.
- To remove the bridge, run `codex mcp remove godot` and
  `claude mcp remove godot --scope user`. Restart each client to reload its server list.
