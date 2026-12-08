# Windows packaging and publication

## Build and verify

- Run `npm ci` here and in the selected Vite game. Kota uses the working-tree contents of Git-tracked
  files under `game/`. Stage new runtime files before packaging them.
- From the repository root run `node tools/releases/package.mjs launcher 1.0.0` or
  `node tools/releases/package.mjs the-rift 1.0.0 C:/path/to/approved-cover.png`. Use a catalog ID
  and a fresh semantic version. The launcher packs a self-contained .NET 10 Windows x64 executable.
  Phaser games use the pinned Electron runtime. The release directory under `out/`
  contains `manifest.json`, `win-x64.zip` and an optional `cover.png`.
- Run `dotnet run --project tools/releases/tests` for the release fixtures. Pass a package
  directory after `--` to validate and install an actual ZIP in a temporary location.
  With the adventure's Playwright dependency installed, run
  `node tools/releases/tests/desktop-smoke.mjs tools/releases/out/the-rift-v1.0.0` for an
  extracted, offline, two-launch smoke check. Run it from PowerShell or cmd: in Git Bash `tar.exe` is GNU tar and fails on `C:` paths. Follow the [roadmap](../../games/STUDIO-ROADMAP.md)
  for playable acceptance and engine comparison.
- Each release uses the tag `<catalog-id>-v<version>` on its exact source commit. Attach the
  manifest and archive under their original names, plus approved cover art if available. The
  public GitHub API supplies stable releases to anonymous clients. For a Godot title, export
  Windows x64 to a dedicated folder containing only runtime files, then use
  `node tools/releases/package.mjs <id> <version> --runtime <export-folder> <game.exe>`.
  Use a fixed custom user directory per game so saves survive binary updates.
- To withdraw a broken release, remove the GitHub release from the catalog by editing or
  withdrawing it in GitHub. Ship a corrected build with a higher version for users who already
  installed it. The launcher does not downgrade an installed version.
- Build the candidate Pages artifact with `node tools/releases/pages.mjs <empty-output-path>`.
  Confirm the site and active browser games before switching the repository's Pages source to
  GitHub Actions. After a successful launcher install from an actual release, add the game ID
  to `pages-retired.json` for the authorized deployment. Check its old URLs and the calendar
  and tree. The workflow deploys on `main`.
- To add a game, register its ID, title and build folder in `catalog.json`, document its offline
  smoke test and stable profile path, and use its own release tag. The embedded catalog ships
  with the launcher, so give the launcher a new version when adding titles.

## Workstation and editor tools

- **Current baseline.** .NET SDK 10.0.202, Blender 5.1.2, Godot 4.6.3, Node 24, Git,
  Git LFS, Python and uv. Use the repository toolchain before adding software. Install
  [Godot 4.6.3 Standard export templates](https://godotengine.org/download/archive/4.6.3-stable/)
  through the Godot editor and verify a Compatibility project with
  `--headless --path <project> --export-release "Windows Desktop" <absolute-exe-path>`.
  Save a repeatable scene launch command and a capture from the exported build.
- **Mixamo.** Use a free Adobe ID to select a suitable humanoid motion. Start with a library
  character for a dry run. For an original character use an authorized model, optionally
  auto-rig it, download the FBX, retarget in Blender and bake or render the result. Check the
  walk at gameplay size before expanding the batch. Keep the approved source and its credit
  with the game’s asset records. [Adobe’s rigging guide](https://helpx.adobe.com/creative-cloud/help/mixamo-rigging-animation.html)
- **Blender MCP candidate.** Follow the [upstream guide](https://github.com/ahujasid/mcp-for-blender)
  to install a reviewed pinned server and Blender add-on. Register the tested server command
  with `codex mcp add blender -- <command>` and `claude mcp add blender -- <command>`.
  On a disposable scene, verify that each agent can change a pose and return a render from
  the game camera. Record exact versions and executable paths once verified. To remove it,
  use the respective client’s MCP remove command and disable the Blender add-on.
- **Godot MCP candidate.** Use GDScript, text scenes and the Godot CLI first. If a repeat
  editor task benefits from a bridge, build a reviewed pinned revision of
  [Godot MCP](https://github.com/Coding-Solo/godot-mcp), configure the absolute Godot
  console executable path and register its Node entry point in each MCP client. Test the actual
  task in a disposable project and compare it with the CLI. Remove the MCP from each client
  if it adds no practical benefit.
