# Tactics Project (working title)

An original tactical RPG in the style of classic isometric tactics games, with a modern look: 3D height-grid battlefields, a smooth rotating camera, charge-time turns, and facing and height that matter. Everything here is a starting point. Swap in your own story, characters, items and world.

![Battle prototype](docs/screenshots/battle.png)

## What's in the box

- **Playable opening battle** (`game/`, Godot 4.8): four Lv 1 squires ambushed by goblins on a forest road, with dialogue, friendly fire, knockout countdowns and a Lv 50 White Knight ally. Move, act, rotate (Q/E), zoom, enemy AI, win and lose.
- **[Title screen and world map](docs/design/world-map.md)** (`scripts/play.sh`): New Game starts Lincs on the west coast of Valdenhien. Follow the story across four kingdoms, choose routes between 16 settlements and fight road battles, with a 40% chance at each battle spot. Enter a town for its options: save to one of five slots (large towns only), load, open the party menu or quit to the title screen or the desktop. Continue and Load Game on the title screen pick up a saved journey.
- **[Sculpted characters](docs/screenshots/squire-armor.png)** wear their current gear on the battlefield, in dialogue and throughout the menus. [Design an individual piece](art-source/sculpted/README.md) or [export animated GLBs](game/art/squires/README.md#3d-battle-models). The world map stays 2D.
- **[Class uniforms](docs/screenshots/class-uniforms.png)** cover nine jobs in blue for allies and red for enemies. Run `scripts/play.sh uniforms` to compare both teams, male and female models, and armor tiers.
- **[Chapter I enemies](docs/screenshots/chapter-1-enemies.png)** can be inspected in `scripts/play.sh enemies`. Q/E changes the model, left/right turns it, Enter cycles the poses and Esc closes the preview.
- **[Pause](docs/screenshots/pause.png) and [Settings](docs/screenshots/settings.png)** let you check party HP, choose keyboard and mouse or a PC controller, rebind actions and adjust gameplay, display and sound.
- **[Party menu](docs/design/party-and-equipment.md)** (`scripts/play.sh party`) shows a grid of units, the selected unit’s card and the party’s GP and Quest Points (QP). Open a unit to compare gear and preview the new look. Inventory and Options share the tab bar. Chronicle is reserved for story progress.
- **[Job Assignment](docs/design/jobs.md)** (`scripts/play.sh jobs`): change jobs from the party screen. Squire, Chemist and Priest are open from the start. Job levels unlock the Wizard, Knight and White Knight, and a job one requirement away shows greyed out. Victories earn JP in the job fought as. Debug builds list every job.
- **[Items](docs/design/items.md)** (`scripts/play.sh items`). Filter the stash and drop, empty or destroy items. Chemists learn Item at job level 3 and Throw Item at 6. Potions splash adjacent tiles and have fixed strengths. Healing and revival skills and items damage undead units, as do Rejuvenation potions. Units that perish leave loot gems. Battles can also award chests, hidden tiles and victory spoils.
- **Tactics tab in the Godot editor**, built for this game:
  - **Map Editor:** paint heights, terrain and spawns on a grid, with a live 3D preview, undo, validation and one-click **Playtest**.
  - **Game Data:** forms for jobs, abilities, items, units and terrain, with dropdowns for references and validation across all data and maps.
  - **Balance Lab:** damage and hits-to-KO for any attacker, defender and ability, at every height and facing.
- **Omarchy workstation installer** (`omarchy/install.sh`): Godot, Blender, Krita, GIMP, Inkscape, LibreSprite, Pixelorama, Blockbench, Material Maker, Audacity, LMMS, OBS, RenderDoc and more. It also adds a **Tactics Studio** launcher that opens Godot and a project terminal on their own Hyprland workspaces.
- **Agent setup**: `AGENTS.md` (read by Claude, GPT and Qwen), headless tests and an AI-vs-AI smoke battle on every map.

![Map Editor](docs/screenshots/map-editor.png)

## Quick start on Omarchy

```bash
git clone <this repo> ~/Projects/tactics && cd ~/Projects/tactics
./omarchy/install.sh            # add --dry-run first to preview; --help for options
```

Then press **Super+Space**, type **Tactics Studio**, and press Enter. Godot opens on workspace 1 and a terminal in the repo on workspace 2. Click **Tactics** at the top of the editor for the tools. The installer prints the shortcut key it picked; it only uses keys Omarchy hasn't already bound.

Useful options:

- `--with-ollama` installs a local LLM runtime for Qwen (picks CUDA, ROCm or Vulkan from your GPU).
- `--with-export-templates` adds what you need to build release binaries.
- `--with-aseprite` builds Aseprite from source.
- `--uninstall` removes the launcher and shortcut. Packages stay.

## Everyday commands

```bash
scripts/test.sh                  # all checks (run before committing)
scripts/play.sh                  # the title screen: New Game, Continue, Load Game, Options
scripts/play.sh opening_ambush   # play the opening battle on its own (--watch=1,3 to watch seeds)
scripts/play.sh world             # depart from Westhaven (--atlas previews the full map in debug)
scripts/play.sh broken_causeway  # play a map as a plain skirmish
scripts/play.sh party            # party and equipment screens (opening stash; --sample for the dev sample)
scripts/play.sh items            # Inventory tab of the party menu
scripts/play.sh party --options  # Options tab of the party menu
scripts/play.sh jobs             # Job Assignment (debug builds: F2 player view, - / = job level)
scripts/play.sh uniforms fletcher   # compare one shared job by job ID
scripts/play.sh enemies big_parrot  # preview any of the 25 new enemies by unit ID
scripts/play.sh --battle=res://dev/chemist.json  # practice both commands and every potion size
scripts/format-data.sh           # tidy JSON after hand edits
```

## PC controls

- Press **P** or **Start**, or click **Pause**, even during dialogue, movement or an enemy turn. **Esc** backs out of an open battle choice first. Otherwise it pauses.
- Keyboard and mouse are the default. Click a command or tile, or use the arrow keys and **Enter**. **Backspace** cancels a choice or skips the current dialogue sequence. **Q/E** rotate the camera. The wheel or **= / −** zoom.
- Choose **Settings → Controls → Controller** for a connected PC gamepad. Use the D-pad or left stick, **A** to confirm, **B** to go back or skip dialogue, **LB/RB** to rotate and **Y/X** to zoom. Disconnecting the pad restores keyboard and mouse until it reconnects.
- In the party menu, **Tab** and **Shift+Tab** or **RT/LT** switch tabs. Use the arrows or D-pad to select a unit, **Enter/A** to open their details and **Esc/B** to go back. **Q/E** or **LB/RB** cycle units, inventory filters or settings pages.
- In Settings, **Q/E** or **LB/RB** switch tabs. Choose a binding and press its replacement. An occupied input swaps the two actions. **Esc** or right-click cancels capture. Pause menus keep their standard controls so you can always repair a binding.
- **Apply settings** saves preferences under `user://settings.json` with a backup. **Cancel** discards edits. Restarting or quitting asks for confirmation and loses battle progress. Spectator mode (`--watch`) keeps its separate **Space** pause.

## Where to change things

- Stats, jobs, abilities, items, characters: **Tactics → Game Data**, or `game/data/*.json`. Loot tables for gems, chests, the lucky tile and spoils: `game/data/loot.json`.
- Maps: **Tactics → Map Editor**, or `game/maps/*.json`. Each map can carry an area tag and a size class: small, medium, large or extra large (Forest Road). Small and medium maps are for random road battles, large and extra large for special encounters and boss fights. Each road battle picks at random from the road's list. Valdenhien's roads pick from Area 1. [Area 1](docs/screenshots/area-1-maps.png) holds Shepherd's Fold, Reedwater Ford, Saltcliff Cove, Greywatch Beacon and Millbrook Weir.
- Story battles (party, scripted damage, dialogue): `game/battles/*.json`, format in `game/src/core/battle_state.gd`.
- Damage formula and facing and height rules: `game/src/core/combat.gd`.
- Turn order: `game/src/core/turn_queue.gd`.
- Battle rules and AI: `game/src/core/battle_state.gd`, `game/src/core/battle_ai.gd`.
- Battle flow and visuals: `game/src/battle/battle.gd`.
- Job tree, unlocks and JP: `game/data/jobs.json` (`assignable`, `requirements`) and `game/src/core/jobs.gd`.
- Party roster, GP, QP, shared stash and equip rules: `game/src/core/party.gd`. Item uses and filters: `game/src/core/items.gd`. Loot rolls: `game/src/core/loot.gd`. Party tabs, equipment and Job Assignment: `game/src/party/`.

The characters, jobs and maps included now are placeholders to replace.

## Suggested next steps

1. Dedicated casting and shield poses for the 3D battle models.
2. Expand the designs for equipment found later in the story.
3. Expand the short map scenes into chapters with scripted battles.
4. Save and load the journey and party.
5. Status effects and area abilities (hit chance and critical hits exist in battle rules).
