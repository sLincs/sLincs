---
name: slincs-godot
description: Start here for any sLincs (Lincs' Crusade of Magic and Vigor) work in Godot. Project orientation, where each kind of change belongs, which sLincs skill to load next, and how to verify with the pinned engine.
---
# sLincs project guide

Locate the checkout by `game/project.godot`, `scripts/GODOT_VERSION` and `game/addons/tactics_tools/plugin.cfg`. On Omarchy the usual path is `~/Work/sLincs`. Cloud threads work in their own clone. Confirm the target and current branch before editing. The Squires tab and `game/art/squires/` exist only on branches that include the art work. Read the current `AGENTS.md` at the repo root. Where it disagrees with this skill, follow `AGENTS.md`.

## Choose the owner of the change

- Pure grid rules, movement, charge time, combat and unit construction live in `game/src/core/`. Keep them deterministic, independent of scene nodes and covered by tests. Pass a seeded RandomNumberGenerator when randomness is part of the task.
- The party and equipment screens in `game/src/party/` (code-built, styled by `MenuStyle`) read `Party` in `game/src/core/party.gd`, which owns the roster, shared stash, GP, Quest Points (QP), equip checks, derived stats and save data. `scripts/play.sh party` opens the Units grid. Open a member for details and Equip or Change Job. Tab/Shift+Tab and RT/LT switch tabs, skipping the disabled Chronicle. `--sample` loads the dev stash and balances. `scripts/play.sh items` opens Inventory (filters, uses and discarding in `Items` and `Party`). `scripts/play.sh party --options` opens the shared settings editor. Check with `scripts/test.sh --only=party`. `scripts/play.sh jobs` opens Job Assignment (`job_screen.gd`); the job tree lives in `Jobs` (`game/src/core/jobs.gd`), each member's job levels, JP and job changes in `Party`. Debug builds open it in dev view (every job; F2 switches to player view, − / = change the chosen job's level). Check with `scripts/test.sh --only=job`. Job Assignment stands each listed job on a raised fieldstone turntable (`JobScreen.JobRing`, `stone_path.gdshader`) that turns the chosen job to the front over a smooth flagstone floor (`stone_floor.gdshader`, `MenuStyle.page(parent, true)`); the arrow keys or gamepad turn it. Each job is a photo of the member's 3D battle model in it, with the gear they would keep (`FigureBooth` in `figure_booth.gd`: one render per frame, largest figure first, cached per outfit; headless tests queue but never shoot). The job tiles ignore mouse hover and clicks to prevent rotation under a resting pointer.
- Every panel uses the procedural pixel-leather style `MenuStyle.Leather`: role `LEATHER` for menu panels, battle HUD and pause/settings frames, `CARD` for name cards, plates and chat bubbles. Colors come from the player's menu theme (`MenuStyle.SKINS`, picked under Settings → Display & audio → Menu theme, saved as GameSettings `theme`; Saddle Leather is the default). Keep controls on panels neutral (dark translucent) so they suit every theme. Labels have no shadow by default. Use `MenuStyle.label_shadow()` only for the dialogue box, title and Enter town menus and the world map chapter heading. Keep the region name unshaded. `GameFonts` supplies smooth custom faces, including 24 px dialogue. The default font and system fonts use pixel rendering (`[gui]` in project.godot and `MenuStyle.pixel_text`). Give new panels the same style instead of a flat box.
- The main scene is the title screen (`game/src/world/title_screen.gd`, `scripts/play.sh` with no arguments): New Game, Continue, Load Game, Options. `scripts/play.sh world` starts the world map at Westhaven. Debug builds accept `--atlas` to preview all roads. `WorldTravel` in `game/src/core/world_travel.gd` owns story progress, shortest paths, encounters (every battle spot is 40%, and a fight picks one of the road's `battles` at random), the traveling party, play time, the save rule (`save_problem`: large towns only, between trips) and its save data. `SaveGame` (`game/src/core/save_game.gd`) owns the five slot files with checked writes and a `.bak` fallback; bump its `VERSION` and migrate when a change breaks old saves. `game/src/world/` draws the chart, walks Lincs and holds the town menu (`town_menu.gd`, opened by Enter town on the current settlement) and the slot list (`save_menu.gd`). See `docs/design/world-map.md` and run `scripts/test.sh --only=world` and `--only=save_game`.
- The battle controller and HUD in `game/src/battle/` own input, presentation and turn flow. Articulated figures live in `game/src/battle/models/`. Terrain shared by the game and editor lives in `game/src/shared/map_builder.gd`. The adjacent `character_art.gd` picks the 2D world-map walk and portrait. Battle dialogue, still portraits and menu figures use the same Sculpted outfit. See `art-source/sculpted/README.md` for the sources, item recipes and bake command.
- Battle preferences and rebindable actions live in `game/src/battle/game_settings.gd`. `pause_menu.gd` freezes the scene and `settings_menu.gd` edits a draft. Pause menus use the project Input Map so a bad battle binding can always be repaired. Check with `scripts/test.sh --only=pause_menu`.
- Game Data reads gameplay tables in `game/data/`. Maps live in `game/maps/`. Story battles (party, scripted damage, dialogue) live in `game/battles/`. The Squires tab and world map read a separate art manifest, `game/art/squires/party.json`. Check the requested screen before choosing a file.
- The editor extension lives in `game/addons/tactics_tools/`. Use typed GDScript, tabs and the surrounding code-built UI patterns. Reserve `@tool` for code that runs in the editor.

## Load the matching skill

- Turn order, movement, facing, height, damage, knockouts, battle events, AI → `slincs-battle-rules`
- Jobs and the job tree, abilities, items, loot tables, units, new schema fields, party roster and equip rules → `slincs-game-data`
- Battle maps, terrain, spawns → `slincs-map-design`
- Tactics editor tabs → `slincs-editor-tools`
- Character looks, outfits, portraits → `slincs-character-art`
- Walk cycles, SpriteFrames, 3D battle poses → `slincs-sprite-animation`
- Opening the editor on the Omarchy VM → `slincs-omarchy-studio`
- Engine-level work, genre design, numbers, UI, saves, story, assets, QA, releases and agent handoffs → the general game-dev skills in the same folder: `godot-engineering`, `tactics-rpg-design`, `game-balance`, `godot-game-ui`, `game-save-system`, `game-narrative`, `game-asset-pipeline`, `game-qa`, `godot-export-release` and `ai-team-handoff`. `new-godot-game` spins a new game off this one.

## Prove the result

Check the engine version in `scripts/GODOT_VERSION`. The scripts prefer `GODOT`, then an engine on PATH, then the pinned cache. If needed, use the repository's checksum-verified downloader and select its result explicitly.

```bash
export GODOT="$(./scripts/get-godot.sh)"
"$GODOT" --version
```

Choose the narrowest applicable filter, for example `scripts/test.sh --only=pathfinder`, `--only=content`, `--only=tools` or `--only=squire_preview`. Filters match file and method names. Check that at least one test ran.

For a performance change, benchmark the opening battle before and after with `game/cli/profile_battle.gd`. It prints frame, script and render times (mean, p95, max), the slowest frames, and draw calls, objects and triangles. It needs a window (Xvfb in the cloud, where lavapipe only roughly stands in for a GPU; the counts are exact everywhere):

```bash
"$GODOT" --path game --fixed-fps 30 -s res://cli/profile_battle.gd -- --frames=900 --watch=1
```

For a visible change, exercise the affected view. On a machine without a screen, capture frames as described in `game-qa`. Before a project commit, run `scripts/test.sh` once for import, tests and a simulated battle on every map and battle file. Read each outcome. A draw can complete a simulation. Review the diff, include relevant script UIDs and import metadata, and keep `game/.godot/` out of Git.

## Keep these skills true

Project skills live in `.agents/skills/`, and `.claude/skills` links there, so Claude and GPT read the same files in Local and Cloud threads. `slincs-*` skills are specific to this game. The others are a general game-dev toolkit that `new-godot-game` copies into new games. When a change alters something a skill states, update that skill in the same commit. That covers file paths, rules, commands, limits and art specs. Keep each SKILL.md short. Move long detail into a `references/` file next to it.
