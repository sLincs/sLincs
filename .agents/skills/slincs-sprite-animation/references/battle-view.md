# Showing sprites on the grid

The Squires tab is an editor preview. For a battle integration, trace `_spawn_units`, `_add_unit`, `_refresh_unit`, `_move_unit` and `_rotate_camera` in `game/src/battle/battle.gd`.

Use an explicit mapping from `BattleUnit.data_id` to the art manifest's stable character ID. Keep `BattleUnit.id` for the individual scene instance, since a map may repeat one unit type. Retain the existing visual for an unmapped unit. Keep the root, health label, selection feedback and alive state.

For a billboard, anchor the boots at `MapBuilder.cell_to_world(map, u.cell)`. Preserve the existing movement tween and update facing from each path segment. Start the walk at movement start and return to the passing pose at rest.

Choose the displayed clip from the projected world facing. One way is to project the unit position and a second point one grid direction away with the active camera. Normalize the resulting screen vector and choose the nearest of the eight screen directions, using positive screen Y for S. Recompute during camera rotation, including for stationary units. Keep the combat vector in grid space.

Rotate Q/E through a full orbit with a fixed attacker and defender. Verify that their artwork turns while the underlying facing bonus, reachable cells and initiative stay constant. Check climbs, downhill landings, two instances of the same unit, and a unit with missing art.
