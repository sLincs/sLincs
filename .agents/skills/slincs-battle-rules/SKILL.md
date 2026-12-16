---
name: slincs-battle-rules
description: Implement or debug turn order, facing, height bonuses, ability targeting, AI decisions and combat balance in the sLincs grid battle. Use for rule and simulation changes.
---
# Deterministic tactical battles

Trace the action from `game/src/battle/battle.gd` into `game/src/core/`. Reproduce the smallest failing turn with a `TestCase` in `game/tests/test_*.gd`. Use `make_map` and `make_unit` from `test_case.gd`. State the expected cell, amount or actor before changing the rule.

## Preserve the distinctions

- Movement uses `Pathfinder.reachable` and `path_to`. Travel cost is charged on entry. Jump is checked at each edge. Enemy blockers stop passage. Allied cells may be crossed, then excluded from destinations. A path includes both ends. Test an alternate cheap route and an unreachable target.
- Ability range uses Manhattan distance and a separate vertical cap. Test the exact minimum, maximum and first excluded cell. The defender's world facing determines the side. Ties on the two grid axes currently favor X. Turning the camera must preserve the outcome.
- Compare `Combat.compute_on_map` with `Combat.apply`. The former returns a positive amount. The latter spends MP and returns the signed change in HP after clamping. Check physical, magical and healing behavior separately. Physical attacks use facing. Height uses attacker height minus defender height and a cap.
- `TurnQueue.next_actor` advances charge for living units. Higher charge wins, then lower spawn order. `end_turn` charges for movement and action independently. `preview` assumes full turns and must leave live charge unchanged. Test a wait, a tie and a fallen unit.
- Enemy AI currently lives in `_run_ai_turn` in `game/src/battle/battle.gd`. It scores every stop cell × foe × usable ability with `Combat.compute_on_map`. The score is the damage capped at the foe's HP, plus 50 for a KO, minus 0.1 × path cost. Heal abilities are skipped. With no target in reach it walks toward the nearest foe. To change AI behavior, move the scoring into a `src/core/` function with tests first instead of growing the scene script (AGENTS rule 1). Then check turn counts on every map with `scripts/test.sh`.

Keep UI forecasts and AI evaluation on the same core rule path. Use seeded inputs for stochastic changes. Run the relevant `scripts/test.sh --only=combat`, `--only=turn_queue` or `--only=pathfinder` filter. Check the concrete scenario in Balance Lab or battle. For balance work compare turn counts and winners alongside the intended tactical change. A single victory does not establish balance.
