# Party and equipment screens

Between battles the player manages the roster and changes gear. Open both screens with `scripts/play.sh party`, or open `game/scenes/party.tscn` in the editor and press F6. They load the story roster with a dev sample stash. Add `--no-stash` to see the story's real, empty stash.

![Party screen](../screenshots/party.png)

![Equipment screen](../screenshots/equipment.png)

Files: rules in `game/src/core/party.gd`, screens in `game/src/party/` (`party_screen.gd`, `equip_screen.gd`, shared look in `menu_style.gd`), sample stash in `game/dev/sample_party.json`. Tests: `game/tests/test_party.gd` (rules) and `game/tests/test_party_screen.gd` (screens, keys, preview).

## Rules

- **Roster.** Members join from `data/units.json` with their starting job, level and gear, then keep their own state. Levels run 1 to 99. Nobody joins twice.
- **Shared stash.** One inventory for the whole party: item id and count. Equipping takes the item out of the stash. Whatever the slot held goes back in.
- **Equip checks.** Seven gear slots: weapon, shield, head, armor, hands, feet, accessory. An item must be in the stash, go in that slot and have a level no higher than the wearer's. Consumables can't be worn. A refusal changes nothing and gives the reason the screen shows.
- **Guests.** An AI-controlled ally (Odran) joins as a guest with story-locked gear. The roster shows him, and his gear can't be changed or taken off.
- **Stats.** Job base stats grow with level, then gear adds flat bonuses. The screens get every number from the same code a battle uses (`BattleUnit.from_record`), so the menu and the battle always agree.
- **Comparison.** Before anything is worn, the screen shows each stat before and after, with the change.
- **Perishing.** A member who perishes leaves the roster for good. The gear they wore goes with them and doesn't return to the stash.
- **Recovery.** HP and MP aren't kept between battles. Victory restores every survivor, so the roster always shows full HP and MP.
- **Saving.** `Party.to_dict()` and `Party.from_dict()` round-trip through JSON (version 1). A save that fails validation never loads halfway: unknown ids, out-of-range levels, gear in the wrong slot or above the level, bad counts and newer versions are all refused with reasons. No save slots or files exist yet.

## Party screen

- Roster: chat face, name, job, level, HP and MP bars with numbers, and SPECIAL (Lincs, Odran) or GUEST (Odran) badges.
- Detail: the full-body sprite for the worn gear, face, stats, the seven slots with rarity-colored names, and learned abilities only. Odran's Lv 60 Sanctuary stays hidden at Lv 50.
- Actions: **Equip**, and **Change Job** greyed out with "Unlocks later in the story." Equip is greyed out for a guest. Focusing a greyed action shows why.

## Equipment screen

- Left: face, the sprite for the gear being looked at, the look's name, then HP, MP, Move and Jump.
- Middle: the seven slots, then ATK, DEF, MAG, RES and SPD. While an item is focused they show before → after and the change (+3 in green, -1 in red).
- Right: owned items that fit the slot. Wearable items come first, then higher level, rarer, and by name. Items above the wearer's level stay listed, greyed out, with the level in red and "Requires Lv 50." Remove (when the slot holds something) puts the item back in the stash. Below the list: rarity, slot, level, description, bonuses and any reason it can't be worn.
- The face reacts to what's being tried: joy when the five combat stats rise in total, worry when they fall.
- Q/E (LB/RB) moves to the previous or next member whose gear can change, skipping Odran.

Rarity uses the art manifest's `rarity_accents`: Uncommon green, Rare blue, Epic purple, Legendary orange, Common plain. Names lift the accent slightly for contrast on the dark panels. One diamond pip per tier above Common, in the exact accent, means rarity never depends on color alone.

## Look and art fallback

The preview, the party screen and the battle all pick the art with `CharacterArt.outfit_index`. This draws the biggest baked outfit whose items the member is all wearing, so the art never shows gear the member lacks. Removing Lincs' Grandfather's Sword previews his unarmed sheet. A gear combination without its own outfit falls back to the closest drawn look. An orange dev note under the sprite names the worn items it leaves out ("Not drawn yet: Iron Blade"). A member without any art gets a plain silhouette and an initial instead of a face.

## Controls

Arrows, D-pad or left stick choose. Enter, Space or gamepad A selects. Esc, gamepad B or right-click backs out one step. Q/E, PageUp/PageDown or LB/RB switch members. Hovering with the mouse moves the selection, so mouse and keys always agree. The project Input Map adds A and B to `ui_accept` and `ui_cancel` and defines `menu_prev` and `menu_next`. The pause menu shares these defaults. In battle the player can choose an input device and remap actions in Settings.

Base layout 1600 × 900. It is checked at 1280 × 720, 1280 × 800 and 2560 × 1080. Wider screens keep a centered column at most 1720 wide.

## Decisions to confirm (owner)

1. **Odran in the roster** as a guest with story-locked gear (the default you suggested). Other options: let the player manage his gear, or leave him out of the roster.
2. **No job restrictions on gear.** Any job can wear any item once its level is reached, so a Lv 46 squire could wear the Dawnsworn Helm.
3. **Level-locked items stay listed**, greyed out with the reason. They are owned, so the menu rule allows showing them. The alternative is hiding them.
4. **Grandfather's Sword can be taken off** and handed to another squire. Should personal items be bound to their owner? The opening battle's "never misses" rule only applies to Lincs.
5. **Baked outfits vs. layered gear art.** Gear combinations without a baked outfit fall back to a smaller look. For example, Imani in a Chain Coat draws her plain uniform: no cap, gloves, boots or sword. Making every combination accurate needs either a gear layer per item on the walk sheets or a baked outfit per combination.
6. **The reacting face** (joy or worry while comparing). Keep, tune or drop it.
7. **Change Job is greyed out**, like Swap in battle. The alternative is hiding it until it unlocks.
8. **Dev sample stash** uses existing items only: a few Common weapons and armor, an Uncommon Chain Coat and Swift Boots, a level-locked Rare helm and Epic blade, and three Healing Tonics. No low-level shield, accessory or Legendary item exists yet. The real starting stash is yours to pick.

## Not built yet

Battles still build units from `data/units.json`, so gear changed here doesn't carry into a battle yet, and losses in battle don't carry back. Fielding the party from `Party` is the next step (`Party.unit_record` is the bridge). Also not built: save slots and files, EXP and level-ups, Change Job, Master White Knight, and a Legendary item.
