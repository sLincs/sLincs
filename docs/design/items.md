# Items

The party shares one stash. Open the **Inventory** tab in the party menu or with `scripts/play.sh items`. For a practice battle with a job level 6 Chemist and all four potion sizes, run `scripts/play.sh --battle=res://dev/chemist.json`. The opening battle keeps its original roster and supplies.

![Magic Potion in the shared stash](../screenshots/items.png)

## Chemist commands

- At **job level 3**, **Item** lets the Chemist use a potion on themselves or a unit one tile north, south, east or west. The height difference can be up to two steps.
- At **job level 6**, **Throw Item** reaches one to four tiles by Manhattan distance, up to three steps higher or lower. Trees, rocks and other unwalkable terrain block throws. So does ground more than two steps above the straight line between the tiles. Units and gaps in the map let throws through.
- The target tile must hold a standing or knocked-out unit. A potion with `area` 1 splashes the center and the four adjacent tiles, friend or foe, at any height. The forecast lists everyone affected and flags enemy healing, friendly fire and harm to the undead.
- The two commands come from job passives in `jobs.json` and `abilities.json`. The command IDs are `item` and `throw`. Each passive unlocks when the unit’s `job_level` reaches its `unlock_level`. The opening Squires and Odran know neither command.
- Items cost no MP. Each unit in the splash rolls separately. A legal use or throw spends one copy even if every roll fails.

![Staged example with Lys as a Chemist. Throwing a Large Healing Potion heals Lincs and the nearby goblin, and damages Pip under the undead effect.](../screenshots/items-battle.png)

## Potion sizes and progression

Healing, Magic and Rejuvenation potions come in four sizes, in order of discovery. Each is a separate stash item with fixed `restore_hp` and `restore_mp` in `game/data/items.json`. Use and throw give the same amount, regardless of the user’s MAG, level or gear. Recovery stops at the target’s maximum.

The current tuning is provisional.

- **Healing Potion** restores 7 HP. Large restores 14, Super 28 and Huge 56.
- **Magic Potion** restores 5 MP and leaves HP unchanged. Large restores 10, Super 20 and Huge 40.
- **Rejuvenation Potion** restores both amounts for its size.
- **Revive** has one size and restores 20 HP to a knocked-out living unit. The four battle-effect potions also have one size each.
- **Healing Tonic** is a separate sample item that restores 7 HP.

Opening Ambush starts the party with only the base sizes. As with Healing Potions, later battles can award `large_magic_potion`, `super_magic_potion` and `huge_magic_potion` in order. The story currently ends after the opening fight. All four sizes are available in Chemist Practice. Existing bottles keep their strength.

## The undead

A job with `undead` set or the `undead` battle effect makes a unit undead.

- Healing and revival skills can target standing undead allies and enemies. They deal the HP they would normally restore. For example, Second Dawn deals half the target’s maximum HP. The AI can use these skills against undead enemies.
- Healing, revival and Rejuvenation items deal their fixed HP amount to each standing undead unit in the splash. Rejuvenation grants them no MP. Magic Potions still restore MP to undead units.
- Neither skills nor items can revive a fallen undead unit. If a temporary undead effect wears off, revival works again through countdown zero.

## Other items

- **Throwing items** can only be thrown. Throwing Knife, Hatchet and Javelin hit as physical weapons. Fire Flask casts Flame Burst and can burn allies in its splash. Its extra `items` category lists it under both Items and Weapons.
- **Equipment** goes in Weapon, Shield, Head, Chest, Gloves, Legs, Boots, Necklace, Ring or Belt. Greaves use the boot art for now.
- A thrown weapon uses the thrower’s ATK with its own ATK in place of the worn weapon’s. Throw Item has a 5% miss chance. Dodge and block are each 10% from the front and lower from the side and back.
- Each item’s `discard` sets the action for removing loose copies. Gear and throwing items use Drop, potions use Empty, and Fire Flask uses Destroy. Grandfather’s Sword is marked `keep`, which prevents discarding or throwing it.

## Inventory tab

- Filter by All, Items, Head, Necklace, Chest, Belt, Gloves, Ring, Legs, Boots, Weapons or Shields. Each tab counts distinct items.
- **Items** groups potions (`consumable`), miscellaneous items (`misc`) and quest items (`quest`). Use `discard: keep` for items the player must retain. Only potions qualify for the battle Item command.
- Each row shows the name in its rarity color, available actions and quantity. Details include bonuses, potion strength and the commands used in battle.
- Drop, Empty and Destroy ask whether to remove one copy or the entire stack. Cancel leaves the stash unchanged.
- Tab and Shift+Tab or RT/LT switch party tabs. Returning to Inventory restores the filter and selected item. Q/E, PageUp/PageDown or LB/RB change filters. Up and down choose an item. Enter or A starts the discard. Esc, B or right-click backs out one step.

## Pickups and victory spoils

Party members pick up gems, chests and hidden tiles by walking over or onto them. Enemies ignore them. Pickups never block movement.

- **Gems** appear only when a unit perishes on the tick after zero. Until then the body can be revived. On death the body vanishes in smoke and the gem holds the unit’s `loot` table. Party gems glow blue and enemy gems pink.
- **Chests** come from the battle’s `chests` list. An entry like `{"loot": "forest_chest"}` places one on a random free tile. An optional `"cell": [x, z]` fixes its position.
- **Hidden magic tiles** are added only when the owner requests one for a particular battle. Omit `lucky` or leave it empty for none. An explicit `"lucky": "lucky_tile"` hides one on a random free tile and uses that loot table. Opening Ambush has two chests and no hidden tile.
- **Victory** rolls each table in `rewards` once. Opening Ambush always pays a Healing Potion and rolls a bonus of 30% Hatchet, 20% Iron Dagger or 10% Silver Ruby Ring. The result screen lists spoils and anything picked up during the battle.

Random placement uses a walkable dry tile without a unit, player spawn or pickup. Placement and loot use a separate random stream seeded with the battle seed plus two. Loot tables in `game/data/loot.json` map item IDs to percentages in file order. The unallocated percentage gives nothing. A certain result consumes no roll. The current odds are placeholders.

## Implementation and remaining work

`game/src/core/items.gd` owns filters and item actions. `party.gd` handles the stash and discard rules. `battle_state.gd` handles commands, targeting, pickups and outcomes. `combat.gd` handles forecasts and `loot.gd` rolls tables. Run `scripts/test.sh --only=items` for item checks.

- The AI does not use Item or Throw Item. Battles still have their own inventory until they field the roster from Party.
- No story units or effects grant undead yet. Anti-Poison, Wake-Up, Charm-Reversal and Remove-Slow await their battle effects.
- Job changes, earning job levels and later story rewards are still to come. Chemist stats, potion amounts, prices and item descriptions await review.
