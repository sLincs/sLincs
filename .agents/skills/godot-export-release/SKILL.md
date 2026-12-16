---
name: godot-export-release
description: Build and ship Godot game releases. Covers export presets and templates, headless command-line exports for Linux, Windows, macOS and Web, version stamping, smoke tests of the exported build, changelogs, and itch.io or Steam uploads. Use when making a playable build, demo or release.
---
# Godot export and release

Publishing is the owner's call. That includes itch.io and Steam uploads, public links and release tags. Prepare everything, then ask before anything goes out.

## Prerequisites

- Export templates must match the engine build exactly. Install them from Editor → Manage Export Templates. Or download `Godot_v<version>_export_templates.tpz` from the same release page and extract its contents to `~/.local/share/godot/export_templates/<version>/`, where the folder name looks like `4.8.stable`.
- Commit `export_presets.cfg`. Keep signing passwords, keystores and encryption keys out of it. Godot keeps those in `.godot/export_credentials.cfg`, which must stay ignored.

## Build

- Run the full test suite first. Never ship a build with failing tests.
- Export from the command line: `mkdir -p build/linux && godot --headless --path game --export-release "<preset name>" ../build/linux/game.x86_64`. The output folder must exist, or the export fails. Use `--export-debug` for test builds and `--export-pack` for a `.pck` only.
- Stamp the version in one place, `application/config/version` in `project.godot`. Show it on the title screen and in bug reports.
- Leave tests, tools, editor add-ons and source art out of the export with the preset's filters. They are packed by default. To see what ships, export a zip with `--export-pack "<preset name>" /tmp/check.zip` and run `unzip -l` on it. Data files that code reads with `FileAccess` (JSON tables, maps) must be in the list.
- Web exports with thread support need COOP and COEP headers from the server. Exporting without threads avoids that. Test in a real browser either way.

## Smoke-test the build

- Launch the exported build, not the editor. Walk the main flow the game actually has: today that may be one battle start to finish. Once title, save and load exist, add them. On a machine without a screen, capture frames as described in `game-qa` as proof.
- Check for console errors, the right version string, missing textures, working audio, keyboard and gamepad input, and the fullscreen toggle.
- Test on the weakest machine you support. The Compatibility renderer covers low-end hardware and the web.

## Notes and artifacts

- Write the changelog for players: new, changed, fixed, known issues.
- Name artifacts `<game>-<version>-<platform>.zip` and record `sha256sum` checksums.
- Tag the commit (for example `v0.3.0`) only after the owner approves.

## Distribution, after approval

- itch.io: `butler push build/linux <user>/<game>:linux --userversion 0.3.0`, using the owner's butler login.
- Steam: SteamPipe through `steamcmd` with app and depot scripts. Credentials stay with the owner.
