# Agent guide: Tactics Project

Original tactical RPG (working title). Godot 4.8 + GDScript. 3D height-grid battles, rotating isometric camera, charge-time turns, facing and height bonuses.

**Original content only.** Story, characters, names, items, world, art, music and maps are ours. Never copy text, names, art, music or maps from Final Fantasy Tactics or any other game. Genre mechanics (grids, jobs, facing, height, turn order) are fine.

## Layout

```
game/                      Godot project. Open this folder in Godot.
  data/*.json              Content tables: terrain, jobs, abilities, items, equipment_sets, loot, units
  maps/*.json              Battle maps. Edit with the Map Editor.
  battles/*.json           Story battles: map, party, scripted damage, dialogue events
  dev/*.json               Dev samples, never story content (the sample stash for the party screens)
  art/squires/             Character art: walk sheets, faces, party.json manifest
  src/core/                Pure rules, no nodes: GameData, BattleMap, Pathfinder,
                           TurnQueue, Combat, BattleUnit, BattleState, BattleAI, JsonUtil,
                           Party (roster, shared stash, GP, QP, equip rules, save data),
                           Items (what an item can do, screen filters), Loot (loot rolls),
                           Jobs (job tree: unlocks, visibility, JP), WorldTravel (story,
                           roads, encounters), SaveGame (five save slots, safe writes)
  src/shared/              Shared by the game and the editor: MapBuilder (3D terrain),
                           CharacterArt (walks and faces for the gear a unit wears)
  src/battle/              Battle scene logic (battle.gd) and HUD (battle_hud.gd)
  src/party/               Party tabs (Units, Inventory, Chronicle, Options), equipment,
                           Job Assignment and MenuStyle
  src/world/               Title screen (the main scene), world map, town menu, save slots
  addons/tactics_tools/    Editor "Tactics" tab: Map Editor, Game Data, Balance Lab, Squires
  tests/                   Headless tests: tests/test_*.gd, methods named test_*
  cli/                     Headless helper scripts
scripts/                   test.sh, format-data.sh, play.sh, get-godot.sh
omarchy/                   Workstation installer + Tactics Studio launcher
.agents/skills/            Agent skills: slincs-* for this game, plus a general game-dev toolkit; .claude/skills links here
```

## Commands

- `scripts/test.sh` runs everything: import, tests, an AI-vs-AI battle on every map and battle file. It must pass before every commit.
- `scripts/test.sh --only=pathfinder` runs just the matching tests.
- `scripts/format-data.sh` reformats JSON after hand edits. Tests fail on unformatted data.
- `scripts/play.sh` opens the title screen (New Game, Continue, Load Game, Options), the game's main scene. `scripts/play.sh [name]` runs `battles/<name>.json`, else `maps/<name>.json`; options alone (such as `--watch=1,3`) run the opening battle. `scripts/play.sh world` starts the world map at Westhaven. `scripts/play.sh party` opens Units with the opening roster and stash. Add `--sample` for sample gear, GP and QP or `--options` for Options. `scripts/play.sh items` opens Inventory and `scripts/play.sh jobs` opens Job Assignment.
- No Godot on this machine (cloud sandbox)? Run `scripts/get-godot.sh` once. The other scripts find it.

## Rules

1. Game rules live in `src/core/` as plain code with tests. Scenes and UI call into them; they don't hold rules.
2. Content lives in `data/*.json`. To add a field, add it to `GameData.SCHEMA` with a default. The Data Editor and validation pick it up. References between tables go in `GameData.REFS`, fixed choices in `GameData.ENUMS`.
3. Combat stays deterministic. Any randomness takes a seeded `RandomNumberGenerator` as a parameter.
4. Use typed GDScript and tabs. Put `@tool` only on scripts the editor runs (core, shared, addons).
5. Build UI in code like the HUD and tools, unless a scene is clearly better. Keep hand edits to `.tscn` files small.
6. Commit the `*.uid` files next to scripts. Never commit `game/.godot/`.
7. One behavior per branch or thread. Don't reformat files you didn't change.
8. Large source art and audio (`.blend`, `.kra`, `.psd`, `.wav`...) go through Git LFS (see `.gitattributes`). If such files look like tiny text files, run `git lfs install && git lfs pull`.
9. Everyone uses the Godot version in `scripts/GODOT_VERSION`. Upgrading is a team decision.
10. Start with the `slincs-godot` skill. If a change makes a skill in `.agents/skills/` wrong, fix the skill in the same commit.
11. Push every finished update straight to `main`, without a pull request (owner's standing instruction). After the commit, run `git pull --rebase origin main` (`--no-rebase` if your unpushed commits include a merge). If that brings in new commits, rerun `scripts/test.sh`. Then run `git push origin HEAD:main`. Never force-push.

## Team

- **Owner (creative director):** story, characters, world, art direction. Has the final say on design.
- **Claude (Opus):** architecture, core systems, reviews, hard bugs.
- **GPT Astra:** features, UI/UX, editor tools, content pipelines.
- **Qwen (local):** small, scoped tasks: one file or function, data entry, balance passes, tests for existing code, docs.

Handing a task to Qwen: name the exact file and function, the expected behavior, and the check to run (`scripts/test.sh --only=...`). Keep the context to roughly 200 lines.

Parallel work: one Cloudroom thread per feature, each on its own branch. Don't have two agents editing the same `data/*.json` file at the same time.
