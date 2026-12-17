# Opening battle: Opening Ambush

The first fight, right after the opening scenes and credits. It teaches commands, forecasts and the Job system, then introduces Lincs' mentor, a Lv 50 White Knight. Play it with `scripts/play.sh` (no argument).

Watch both sides play with `scripts/play.sh --watch=1,3`. The camera shows the entire field before zooming in. Space or the playback button pauses and resumes. The next seed starts automatically. Press R on the final result to replay the list.

Forest Road is 28 × 27 tiles. The four goblins start 2, 3, 4 and 1 tiles from their closest squire. The trees block movement and stay in the same places across runs. The battle seed can change which equally short route a goblin follows without consuming a combat roll.

Files: `game/battles/opening_ambush.json` (party, rules, dialogue), `game/maps/forest_road.json` (map), units and gear in `game/data/`. Tests: `game/tests/test_opening_battle.gd`.

## Flow

1. Four Lv 1 squires walk a forest road: Lincs (hero), Imani, Pip and Lys. Four Lv 2 goblins circle them: three ahead, one behind.
2. Short opening dialogue, then a tip on Move, Attack and the forecast.
3. Once everyone on the field has had one turn (round 1), Odran arrives on the road south of the party at (13, 18) and acts next. He says "Steady, squires! This fight is yours. I'll see that no one falls for good."
4. The goblins win the fight. Goblin AI leaves Lincs for last. Odran holds back: he guards, walks to anyone whose countdown is nearly out and revives them, but doesn't attack yet.
5. When Lincs goes down, the goblin that dropped him steals Grandfather's Sword. Lincs and Odran speak, the goblin taunts them and runs off the map with the sword.
6. The theft releases Odran (`ai.hold_back` until flag `grandfathers_sword_stolen`). He cleans up the rest. On victory everyone knocked out gets back up, and the sword stays stolen (the hook for a later quest).

## Rules in this battle

Scripted in the battle file's `rules` (first match wins), so other battles use the normal damage formula.

- Goblin vs squire: always hits for 52–54% of the squire's max HP, with a 20% chance of a 55% critical. Squires have 40 HP, so a hit deals 21 and a critical 22. An ordinary hit always stays below a critical. Two hits knock a squire out.
- Squire vs goblin: always misses ("Too nimble for a Lv 1 Squire.").
- Squire vs squire: 50% (friendly fire).
- Lincs with Grandfather's Sword vs goblin: never misses, 48% (19 of 39 HP).
- Lincs vs ally: 60%.
- Knight vs goblin: normal formula. Every attack he has one-shots a Lv 2 goblin, even at the worst height and facing (checked in tests).

Movement: squires move up to 2 tiles in one straight line (north, south, east or west); terrain and height can stop them. Jump 1. Goblins move up to 3 in a straight line, jump 2. Attack hits the one tile chosen directly north, south, east or west, so a squire can hit a friend standing there.

## Menus

- Squires: Move, Attack, Item, Swap, Skip. Swap is greyed out ("Unlocks later in the story.").
- Knight (AI-controlled; the menu shows what he picks): Move, Attack, Skill, Shield, Item, Swap, Skip. Swap is greyed out ("Special characters can't be swapped out.").
- Skill and Shield show only learned abilities. Item shows only what the party owns. The party starts with nothing, so it shows "Inventory is empty".

## Knockout

- At 0 HP a character is knocked out, not dead. The countdown appears showing 5.
- It ticks after each of that character's own turns: 5, 4, 3, 2, 1, 0. At 0 they can still be revived. The tick after 0 is the end: the character and the gear they wear are gone for good.
- If a special character (Lincs, the knight) is gone for good, it's Game Over.
- The timer is live in this battle. Odran has enough MP for eight casts of Second Dawn. A long chase can still cost a party member if Odran runs out of MP or cannot reach them in time.

## The knight

- White Knight, Lv 50 of 99. Special, AI-controlled for the whole game, friend of Lincs' father.
- Gear: Dawnsworn set. The blade and plate are Epic, the shield, helm, gauntlets and greaves Rare.
- Lv 50 stats: HP 256, MP 98, ATK 60, DEF 69, MAG 33, RES 44, SPD 11, Move 4, Jump 2.
- Skills learned by Lv 50: Radiant Cleave (Lv 10), Mending Light (15), Dawn Lance (20), Second Dawn (revive, 30) and Verdict (40). Shield: Bulwark (5) and Shield Bash. Sanctuary unlocks at 60, so it doesn't show yet. All names and numbers are placeholders to tune.
- Later: grows to 99 with better gear. The first time we see him at 99 his job is Master White Knight (not built yet). Chat-bubble portraits age with level for him and the party (not built yet).

## Decisions to confirm (owner)

Settled: the name Odran; straight-line movement only; goblins leave Lincs for last; the hero is Lincs; the timer stays live; the gear decides the art.

1. **Odran holds back until the theft.** Arriving after round 1 with his full AI, he killed every goblin before anyone fell: the sword was never stolen in 96 of 96 test runs. After round 2 it was the same, and after round 3 the sword was stolen once in 96 runs. Holding back until the theft keeps your round 1 arrival, the live timer and the story.
2. **Critical chance 20%** (the 55% hit). Not in the brief.
3. **A knocked-out turn costs a full turn of time**, so the countdown lasts about 6 rounds.
4. **Speed grows more slowly per level** (2% instead of 8%), so a Lv 50 still gets about 2 turns to a squire's 1. This affects every battle.
5. **Gear names and rarity**: Dawnsworn set; Grandfather's Sword is Rare.
6. **Squire friendly fire is always on.** The 50% applies whenever a squire attacks a tile with a teammate in it.
7. **Game title.** You wrote "Lincs' Crusade of Vigor and Magic"; the repo and skills say "of Magic and Vigor". Nothing was renamed.

## Not built yet

Items (the Item menu works but the party owns nothing), Swap, Master White Knight, aged portraits, the sword quest, attack and hurt animations (sprites walk, turn with the camera and lie down when knocked out, but strike with a lunge).
