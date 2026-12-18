# Items

Items are things the party carries in one shared stash. Depending on the item, it can be used with **Item**, thrown with **Throw** or equipped. Some can be dropped, emptied or destroyed to remove them from the stash. Open the Items screen from Party → Items, or straight away with `scripts/play.sh items` (`--sample` for the dev sample stash).

![Items screen](../screenshots/items.png)

![Aiming a Healing Potion: the splash heals Lincs and a goblin and burns an undead Pip. Gems and a chest lie nearby (staged).](../screenshots/items-battle.png)

Files: what an item can do and the screen filters in `game/src/core/items.gd`, loot rolls in `game/src/core/loot.gd`, battle rules in `game/src/core/battle_state.gd` (Item, Throw, splash, gems, chests, spoils) and `game/src/core/combat.gd` (clear throws, the undead), discarding in `game/src/core/party.gd`, the screen in `game/src/party/items_screen.gd`. Data: `game/data/items.json`, `game/data/loot.json`, each unit's `loot` in `game/data/units.json`, and `chests`, `lucky` and `rewards` in battle files. Tests: `game/tests/test_items.gd`, `game/tests/test_battle_items.gd` and `game/tests/test_party_screen.gd`.

## Kinds of item

- **Potions** (slot `consumable`) are used with Item or thrown. A potion needs an `ability` to do anything in battle.
- **Throwing items** (slot `throwing`) are thrown and never worn: Throwing Knife, Hatchet, Javelin and Fire Flask.
- **Equipment** goes in one of ten slots: Weapon, Shield, Head, Chest, Gloves, Legs, Boots, Necklace, Ring and Belt. Any weapon can also be thrown.
- `categories` lists an item under more filters than its slot gives. Fire Flask is a throwing item that also shows under Potions.
- `discard` names the way out of the stash: `drop` (gear and throwing items), `empty` (potions), `destroy` (Fire Flask) or `keep`. Grandfather's Sword is `keep`: it can't be discarded or thrown.

## Items screen

- Filters: All, Potions, Head, Necklace, Chest, Belt, Gloves, Ring, Legs and Boots, plus Weapons and Shields. Each tab shows how many kinds of item it holds.
- Each row shows the name in its rarity color, what the item can do (Use, Throw, Equip) and the count.
- The detail panel shows rarity, type, level, count, description, bonuses and a Uses list in the words of the battle commands.
- The action button reads Drop, Empty or Destroy. It asks first: one, all of them, or Cancel. A `keep` item greys the button out and says why.
- Q/E, PageUp/PageDown or LB/RB change the filter. Up and down choose an item. Enter or A starts the discard. Esc, B or right-click backs out one step.

## Item and Throw in battle

- Both commands come from job passives. The Squire learns **Item** at Lv 1 and the Skirmisher learns **Throw** at Lv 1. A unit without the passive doesn't see the command. The White Knight no longer has Item.
- **Item** uses a potion on yourself or a unit 1 tile north, south, east or west, up to 2 steps higher or lower.
- **Throw** reaches 1 to 4 tiles (Manhattan distance), up to 3 steps higher or lower. Trees, rocks and other unwalkable terrain on the way block it, and so does ground more than 2 steps above the straight line between the two tiles. Units and gaps in the map don't block a throw.
- The target tile must hold a unit, standing or knocked out.
- **Splash.** A potion's `area` of 1 covers the target tile and the tiles north, south, east and west of it. Everyone there is affected, friend or foe, at any height. Heal three teammates and a goblin standing among them heals too. The forecast lists everyone in the splash and tags foes ("Foe!"), friendly fire and the undead.
- A thrown potion works as if used. A thrown weapon or throwing item deals physical damage as if wielded: the thrower's ATK, with the thrown item's ATK in place of the worn weapon's. Throw's chances apply: miss 5%, dodge and block 10% from the front, less from the side and back.
- Fire Flask throws Flame Burst (magic) with a splash. It burns allies in the splash too.
- Items cost no MP. Each unit in the splash rolls on its own. A used or thrown item is gone, even if every roll fails.

## The undead

- A unit is undead through its job (`undead` in `jobs.json`) or the `undead` battle effect.
- Healing and reviving hurt the undead by the same amount, from items and skills alike. The forecast shows it as damage, tagged Undead.
- Nothing revives the undead. A revive splash raises the knocked-out living and burns the standing undead.
- The AI never casts a heal that would burn its own undead ally. No undead units exist in content yet.

## Gems

- When a knocked-out unit's countdown runs out and it perishes, the body vanishes in a puff of smoke and a floating gem takes its tile. Party gems glow blue, enemy gems pink.
- The gem holds the unit's `loot` table from `units.json`. Gems never block movement.
- A party member who walks over or onto a gem picks it up and rolls the table once. Enemies walk past gems.

## Chests and the lucky tile

- A battle file's `chests` list places loot chests: `{"loot": "forest_chest"}`, with an optional `"cell": [x, z]`. A chest without a cell lands on a random free tile: walkable, dry, with no unit, player spawn or other pickup. The battle seed picks it.
- Every story battle hides one **lucky tile** on a random free tile. `lucky` names its loot table (default `lucky_tile`); `""` turns it off. Plain map skirmishes have none. Touching it, by walking over it or onto it, always finds something. It is one hidden tile among hundreds, so finding it is rare.
- The party picks up chests and the lucky tile the same way as gems.
- Opening Ambush has two Forest Road Chests and the lucky tile.

## Victory spoils

- `rewards` lists loot tables rolled once each on a victory. Opening Ambush pays Forest Road Spoils (always a Healing Potion) and Forest Road Bonus (30% Hatchet, 20% Iron Dagger, 10% Silver Ruby Ring).
- The result screen lists the spoils and everything found during the battle.

## Loot tables

- `data/loot.json`: `{"name", "items": {"item_id": percent}}`. One roll from 1 to 100 walks the entries in order. Whatever is left over finds nothing. The percentages add up to 100 at most.
- A sure result (one entry at 100%, or no entries) uses no roll.
- Pickups and loot use their own random stream (the battle seed + 2), so combat rolls stay the same.

## Not built yet

- The AI doesn't use Item or Throw.
- Found items and spoils stay in the battle's inventory. They reach the Party stash once battles field the party from `Party`.
- No undead units or effects in content yet.
- Elixir, Rejuvenation, Anti-Poison, Wake-Up, Charm-Reversal and Remove-Slow still have no battle effect.
- Item prices are placeholders.

## Decisions to confirm (owner)

1. **Who learns what.** The Squire learns Item and the Skirmisher learns Throw, both at Lv 1. Odran lost the Item command.
2. **A Legs slot.** Greaves moved from Boots to Legs. They draw with the boot art until they get their own. Slot names on screen use your filter words: Chest, Gloves, Boots, Necklace.
3. **The undead rule covers healing skills too,** not just items.
4. **Potions scale with the user's MAG.** A Healing Potion uses Mend, so a Lv 1 Squire heals 7 HP.
5. **Thrown weapons are used up,** like potions.
6. **Gems appear when the countdown runs out** (the tick after 0, when the unit perishes). At 0 a unit can still be revived.
7. **One lucky tile per story battle,** and it always holds an item.
8. **New placeholder content:** Throwing Knife, Hatchet, Javelin, Fire Flask and Flame Burst, and first-draft loot odds.
