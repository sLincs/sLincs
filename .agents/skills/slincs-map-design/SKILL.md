---
name: slincs-map-design
description: Create, revise or diagnose sLincs isometric battle maps, elevation, terrain codes, deployment cells and enemy placement. Includes a read-only Godot map check.
---
# Height-grid encounters

Start from one relevant file in `game/maps/`. State the intended tactical decision, such as a short exposed crossing versus a costly protected route. Check the roster's actual move, jump and attack ranges before making a route essential.

## Preserve the grid

- Each cell is `[x, z]`. Arrays and terrain strings are indexed by row Z then column X. Each of `heights` and `terrain` has exactly `depth` rows of `width` entries. Check the raw input before loading. `BattleMap.from_dict` fills omissions and the setters clamp values.
- Use the current limits in `game/src/core/battle_map.gd` and single-character terrain keys in `game/data/terrain.json`. Check actual walkability and move cost. The shared `MapBuilder.cell_to_world` places the unit root at the tile top. True north is −Z and east is +X.
- Use `.` (Terrain → No tile) for missing tiles. These keep a height slot for repainting. `in_grid` includes them for editing, while `in_bounds` and `cells()` exclude them from play, picking and rendering. `MapBuilder.build` merges the field into one `Terrain` mesh (each top plus the walls that show, no bases), and `MapBuilder.cell_at` turns a ray hit on it into a cell. Check that corner cuts leave routes around obstacles.
- Deep water (`w`) costs two movement points. Terrain with `submerges` allows only movement until the unit returns to land. Check routes from the shore and attacks into water.
- Paint `t` for a blocking pine. The terrain's `walkable` field controls movement and its `prop` field draws the tree in the map preview and battle. Tree locations live in the map so combat seeds can be compared on the same field. `terrain_detail.gd` places the scenery by cell seed without adding collisions. Only trees cast shadows. `battle_scenery.gd` fades foreground branches over units, the cursor and marked tiles by giving just that pine the dithered `terrain_detail_fade.gdshader`. Check sightlines from all four angles.
- Keep player spawns and enemy cells disjoint, in bounds and walkable. Enemy records use `unit` and `cell`. Confirm that enemy IDs point to the intended team. The number and order of player cells determine who deploys: the battle file's `party` in order, or for a plain map skirmish the player units in table order.
- Tag each map with `area` (a group label such as `"Area 1"`) and `size` (`small`, `medium`, `large` or `extra_large`, from `BattleMap.SIZES`). Battles ignore both. The Map Editor edits them beside Name. Small and medium maps host random road battles. Large and extra large maps are kept for special encounters and boss fights. Forest Road (28 × 27, about 716 tiles) is the extra large benchmark. Area 1 sets the other classes: small is about 120 tiles (Shepherd's Fold), medium about 250 (Reedwater Ford, Saltcliff Cove, Greywatch Beacon) and large about 500 (Millbrook Weir). Use any outline. `.` tiles shape it.
- Inspect entry lanes from both sides with representative units. A legal spawn can still be isolated by height. Check turn-one range, staging space and routes around allies. Allow intentional isolation when the encounter calls for it.

## Validate

Run [the map check](scripts/check_map.gd) from the repo root. It reads the raw JSON, so it reports structural errors before Godot normalizes the grid, then runs the game's own validation. The optional final argument selects one map resource or an absolute path to a disposable candidate. Omit it to inspect all maps. On a fresh clone, import once first so the class cache exists.

```bash
skill="$PWD/.agents/skills/slincs-map-design"
[ -d "$skill" ] || skill="$HOME/.cloudroom/skills/slincs-map-design"
engine="$(./scripts/get-godot.sh)" || exit 1
"$engine" --headless --path game --import > /dev/null 2>&1  # fresh clone only
"$engine" --headless --path game --script "$skill/scripts/check_map.gd" -- res://maps/training_grounds.json
```

Review warnings about team choice or deployment capacity. For hand edits use the project formatter with care because it rewrites every data, map and battle file. Run `scripts/test.sh --only=content` and play the target via `scripts/play.sh training_grounds` with its actual stem. `play.sh` prefers `game/battles/<stem>.json` over `game/maps/<stem>.json`, and with no argument opens the title screen (options alone, such as `--watch=1,3`, play the opening battle). A pending Map Editor Playtest file (`game/.godot/tactics_playtest.cfg`) overrides `--map` and `--battle` once, so check the printed `Battle map:` (plain map) or `Battle:` (battle file) line before trusting a run.

A story battle in `game/battles/` points at a map and adds the party, damage rules and events (format at the top of `game/src/core/battle_state.gd`). Moving spawns or enemies changes its story tests, so also run `scripts/test.sh --only=opening_battle` after editing `forest_road`. In Map Editor compare paint, undo, save, reopen and Playtest when relevant. To see the map without a screen, capture frames as described in `game-qa`.
