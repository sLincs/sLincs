---
name: slincs-battle-rules
description: Implement or debug turn order, facing, height bonuses, ability targeting, knockouts, scripted damage rules, battle story events, AI decisions and combat balance in the sLincs grid battle. Use for rule and simulation changes.
---
# Deterministic tactical battles

Trace the action from `game/src/battle/battle.gd` into `game/src/core/`. `BattleState` (`battle_state.gd`) owns one battle: units, map, damage rules, story events, party inventory and the seeded RNG. The scene asks it what is legal and animates what it returns. Reproduce the smallest failing turn with a `TestCase` in `game/tests/test_*.gd`: `make_map`, `make_unit`, `make_state`, `place`, `run_events` and `simulate`. State the expected cell, amount or actor before changing the rule.

## Preserve the distinctions

- Movement: the job's `move_pattern` picks `Pathfinder.reachable` (`free`) or `reachable_line` (`line`: straight north, south, east or west, stopping at the first cell it can't enter). Travel cost is charged on entry. Jump is checked at each edge. Standing enemies block passage. Allies may be crossed, then are excluded from destinations, and knocked-out bodies hold their cell too (`BattleState.stop_cells`). A path includes both ends.
- Ability range uses Manhattan distance and a separate vertical cap. Test the exact minimum, maximum and first excluded cell. The defender's world facing determines the side. Ties on the two grid axes currently favor X. Turning the camera must preserve the outcome.
- Attacks hit whoever stands in the chosen cell, allies included (friendly fire). `BattleState.can_target` holds the rest: revive needs a knocked-out ally, heal and guard a standing ally.
- `Combat.forecast` is the one source for hit chance, damage range, critical and note. The HUD shows it, `BattleState.perform` rolls it with `Combat.roll`, and `BattleAI` scores it. A battle file's `rules` override damage (first match wins; see `Combat.match_rule`); otherwise `Combat.compute` applies. `roll` only draws from the RNG when the outcome is uncertain, so 0% and 100% leave later rolls unchanged.
- Knockout: at 0 HP a unit is `KO` for `BattleUnit.KO_TURNS` (5) of its own turns, each charged as a full turn (`TurnQueue.COST_KNOCKED_OUT`). At 0 it is `PERISHED` and its equipment is lost. A battle file with `"can_perish": false` stops countdowns at 1 instead. A special player unit perishing is defeat. Victory brings knocked-out party members back at 1 HP.
- `TurnQueue.next_actor` advances charge for units that take turns (standing or knocked out). Higher charge wins, then lower spawn order. `end_turn` charges for movement and action independently. `preview` must leave live charge unchanged.
- Battle events run once per trigger through `BattleState.take_events` and `apply_command`. The file format is documented at the top of `battle_state.gd`; `validate_battle` checks it.
- The AI is `BattleAI.plan` in `src/core/battle_ai.gd`. It scores every stop cell × target × usable ability with `forecast`: expected damage capped at the target's HP plus 50 × KO chance. It never aims at allies or takes 0% swings, and it leaves units in the battle's `ai.save_for_last` until nobody else stands. It heals allies under 70%, revives sooner as a countdown runs low, otherwise walks toward the nearest foe by walking distance (`walk_distances`, around walls, trees and cliffs), and raises a shield ability when foes are near. Cover new behavior in `test_battle_ai.gd`.

Run the matching filter: `scripts/test.sh --only=combat`, `turn_queue`, `pathfinder`, `battle_state`, `battle_ai` or `opening_battle`. Story battles have tests that sweep seeds and player policies (`TestCase.simulate`); keep them passing. For balance work compare turn counts and winners across maps and seeds. A single victory does not establish balance.
