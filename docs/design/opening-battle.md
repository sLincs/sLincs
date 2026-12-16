# Opening battle: Opening Ambush

The first fight, right after the opening scenes and credits. It teaches commands, forecasts and the Job system, then introduces Ren's mentor, a Lv 50 White Knight. Play it with `scripts/play.sh` (no argument).

Files: `game/battles/opening_ambush.json` (party, rules, dialogue), `game/maps/forest_road.json` (map), units and gear in `game/data/`. Tests: `game/tests/test_opening_battle.gd`.

## Flow

1. Four Lv 1 squires walk a forest road: Ren (hero), Imani, Pip and Lys. Four Lv 2 goblins circle them: three ahead, one behind.
2. Short opening dialogue, then a tip on Move, Attack and the forecast.
3. The goblins win the fight. Goblin AI leaves Ren for last.
4. When Ren goes down, the goblin that dropped him steals Grandfather's Sword. The knight arrives at the south edge. Ren and the knight speak, the goblin taunts them and runs off the map with the sword.
5. The knight cleans up the rest. On victory everyone knocked out gets back up, and the sword stays stolen (flag `grandfathers_sword_stolen`, the hook for a later quest).

## Rules in this battle

Scripted in the battle file's `rules` (first match wins), so other battles use the normal damage formula.

- Goblin vs squire: always hits for 52–54% of the squire's max HP, with a 20% chance of a 55% critical. Squires have 40 HP, so a hit deals 21 and a critical 22. An ordinary hit always stays below a critical. Two hits knock a squire out.
- Squire vs goblin: always misses ("Too nimble for a Lv 1 Squire.").
- Squire vs squire: 50% (friendly fire).
- Ren with Grandfather's Sword vs goblin: never misses, 48% (19 of 39 HP).
- Ren vs ally: 60%.
- Knight vs goblin: normal formula. Every attack he has one-shots a Lv 2 goblin, even at the worst height and facing (checked in tests).

Movement: squires move up to 2 tiles in one straight line (north, south, east or west); terrain and height can stop them. Jump 1. Goblins move up to 3 in a straight line, jump 2. Attack hits the one tile chosen directly north, south, east or west, so a squire can hit a friend standing there.

## Menus

- Squires: Move, Attack, Item, Swap, Skip. Swap is greyed out ("Unlocks later in the story.").
- Knight (AI-controlled; the menu shows what he picks): Move, Attack, Skill, Shield, Item, Swap, Skip. Swap is greyed out ("Special characters can't be swapped out.").
- Skill and Shield show only learned abilities. Item shows only what the party owns. The party starts with nothing, so it shows "Inventory is empty".

## Knockout

- At 0 HP a character is knocked out, not dead. The countdown starts at 5 and drops by one on each of that character's turns.
- Revive before it hits 0, or the character and the gear they wear are gone for good.
- If a special character (Ren, the knight) is gone for good, it's Game Over.
- In this battle the countdown stops at 1 (`"can_perish": false` in the battle file). Normally the knight finishes in time anyway, but a party that keeps running could otherwise lose a squire for good. Victory gets everyone back up.

## The knight

- White Knight, Lv 50 of 99. Special, AI-controlled for the whole game, friend of Ren's father.
- Gear: Dawnsworn set. The blade and plate are Epic, the shield, helm, gauntlets and greaves Rare.
- Lv 50 stats: HP 256, MP 98, ATK 60, DEF 69, MAG 33, RES 44, SPD 11, Move 4, Jump 2.
- Skills learned by Lv 50: Radiant Cleave (Lv 10), Mending Light (15), Dawn Lance (20), Second Dawn (revive, 30) and Verdict (40). Shield: Bulwark (5) and Shield Bash. Sanctuary unlocks at 60, so it doesn't show yet. All names and numbers are placeholders to tune.
- Later: grows to 99 with better gear. The first time we see him at 99 his job is Master White Knight (not built yet). Chat-bubble portraits age with level for him and the party (not built yet).

## Decisions to confirm (owner)

1. **Knight's name.** Working name "Odran" (`units.json` id `odran`). Alternatives: Hollis Dane, Tavin Morrow.
2. **Knight arrives when Ren falls.** If he stood on the field from the start, the AI would one-shot goblins before the theft. Option: show him on the road far away from turn 1.
3. **Movement is straight lines only** (no turns), read from "2 squares straight N/S/E/W". Goblins use the same rule with 3.
4. **Goblins leave Ren for last**, so the theft always comes after the other three fall.
5. **Critical chance 20%** (the 55% hit). Not in the brief.
6. **A knocked-out turn costs a full turn of time**, so 5 countdown turns last about 5 rounds.
7. **Speed grows more slowly per level** (2% instead of 8%), so a Lv 50 still gets about 2 turns to a squire's 1. This affects every battle.
8. **Gear names and rarity**: Dawnsworn set; Grandfather's Sword is Rare. The art branch's Lv 1 outfit (squire vest, practice sword, leather cuffs, belt pouch) differs from this brief's gear (cloth tunic, leather cap, gloves and boots, practice sword). Which one is canon?
9. **Squire friendly fire is always on.** The 50% applies whenever a squire attacks a tile with a teammate in it.
10. **Safety net: nobody can perish in this battle.** Your brief keeps the timer rule ("unless the timer hits 0"), but squires can't hurt goblins, so running away is a natural reaction. In tests, a party that keeps running lost Imani for good every time. The countdown now stops at 1 here. To make the timer fully live, delete `"can_perish": false` from the battle file.

## Not built yet

Items (the Item menu works but the party owns nothing), Swap, Master White Knight, aged portraits, the sword quest, real sprites (units are placeholder capsules).
