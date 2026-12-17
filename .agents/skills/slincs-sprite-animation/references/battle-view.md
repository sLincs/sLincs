# Showing sprites on the grid

Battles draw each unit that has art as an `AnimatedSprite3D` billboard. The Squires tab is only an editor preview. The code lives in `game/src/battle/battle.gd`: `_add_unit_node`, `_add_sprite`, `_refresh_unit`, `_orient_sprite`, `_screen_direction`, `_walk`, `_move_unit` and `_rotate_camera`. `CharacterArt` (`game/src/shared/character_art.gd`) reads `party.json`.

- The mapping goes from `BattleUnit.data_id` to the manifest's `unit_id`. Every goblin instance shares one entry, while `BattleUnit.id` stays the scene instance. A unit without art keeps the stand-in capsule. The root, team ring, health label and picking are the same for both.
- The worn items pick the outfit through `CharacterArt.outfit_index`. `_refresh_unit` swaps the SpriteFrames when gear changes, so a stolen sword disappears at once. The dialogue face comes from the same outfit and the line's `mood`.
- On land the boots sit at `MapBuilder.cell_to_world(map, u.cell)` (`SPRITE_FEET` offset, `SPRITE_PIXEL` scale, manifest `scale`). The billboard is `FIXED_Y`, stretched by 1 / cos(camera pitch) so the art keeps its proportions. `ALPHA_CUT_OPAQUE_PREPASS` keeps edges soft with correct depth. Labels draw above sprites through `render_priority`.
- `_set_immersion` lowers only the body and label as a unit enters deep water. Keep the team ring on the surface and the crown visible. Check both steps of crossing the shoreline, including a knocked-out unit in the water.
- The clip comes from the grid facing relative to the camera's horizontal axes: 0 = S faces the viewer, followed by SE, E, NE, N, NW, W and SW. `_process` recomputes it every frame, so stationary units turn during Q/E rotation. Combat facing stays in grid space.
- The walk plays during movement and flight at `WALK_SPEED`. At rest, the unit holds frame 0, the passing pose. A knocked-out unit lies on its side, facing the camera with its head toward screen right, and its label drops.
- Walk sheets import with mipmaps on and `detect_3d/compress_to=0`. Otherwise Godot would switch them to lossy VRAM compression once 3D uses them.

To check a change, capture frames with Movie Maker (see `game-qa`). Turn the camera through a full orbit (`_rotate_camera`) with a fixed attacker and defender. Confirm the artwork turns while the facing bonus, reachable cells and initiative stay constant. Also check climbs, downhill landings, two instances of the same unit, a knockout and a revive, a gear change mid-battle and a unit with missing art.
