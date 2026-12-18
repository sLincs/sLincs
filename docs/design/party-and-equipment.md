# Party and equipment screens

Between battles the player manages the roster and changes gear. Open both screens with `scripts/play.sh party`, or open `game/scenes/party.tscn` in the editor and press F6. They load the opening roster (the four Squires) and the opening battle's stash. Add `--sample` for the dev sample stash or `--no-stash` for an empty one.

![Party screen](../screenshots/party.png)

![Equipment screen](../screenshots/equipment.png)

Files: rules in `game/src/core/party.gd`, screens in `game/src/party/` (`party_screen.gd`, `equip_screen.gd`, `items_screen.gd`, shared look in `menu_style.gd`), starting stash in `game/battles/opening_ambush.json`, sets in `game/data/equipment_sets.json`, sample stash in `game/dev/sample_party.json`. Tests: `game/tests/test_party.gd` (rules) and `game/tests/test_party_screen.gd` (screens, keys, preview). The Items screen has its own page: `docs/design/items.md`.

## Rules

- **Roster.** Members join from `data/units.json` with their starting job, character level, job level and gear. Both levels run from 1 to 99. Character level governs stat growth and equipment requirements. Job level unlocks the current job’s abilities. Each member keeps a level and JP for every job they take (see `docs/design/jobs.md`). Nobody joins twice.
- **Shared stash.** One inventory for the whole party: item id and count. Equipping takes the item out of the stash. Whatever the slot held goes back in.
- **Equip checks.** Ten gear slots: Weapon, Shield, Head, Chest, Gloves, Legs, Boots, Necklace, Ring and Belt (ids `weapon`, `shield`, `head`, `armor`, `hands`, `legs`, `feet`, `amulet`, `ring`, `belt`). Greaves go on the Legs, boots on the feet. An item must be in the stash, go in that slot, have a level no higher than the wearer's and suit the wearer's job. Potions and throwing items can't be worn. A refusal changes nothing and gives the reason the screen shows.
- **Job rules.** An item's `jobs` limits who can wear it; empty means general gear for every job. A job's `weapons` lists the weapon classes it wields (empty: any) and `shields` allows shields. A learned passive with a `weapon_class` adds a class. Squires wield daggers and long swords, never shields, and two-handed swords once they learn Two Handed! (job Lv 5).
- **Equipment sets.** A set names one job and its pieces. Every piece is Legendary, belongs to one set and needs the set's job. Lincs' Un-obtainable Glory is the Squire set: eight Lv 1 pieces.
- **Special weapons change hands.** Grandfather's Sword can be taken off and handed to another Squire.
- **Guests.** Odran fights under AI control but isn't in the roster. A guest added to a roster explicitly keeps story-locked gear.
- **Stats.** Job base stats grow with level, then gear adds flat bonuses. The screens get every number from the same code a battle uses (`BattleUnit.from_record`), so the menu and the battle always agree.
- **Comparison.** Before anything is worn, the screen shows each stat before and after, with the change.
- **Perishing.** A member who perishes leaves the roster for good. The gear they wore goes with them and doesn't return to the stash.
- **Recovery.** HP and MP aren't kept between battles. Victory restores every survivor, so the roster always shows full HP and MP.
- **Saving.** `Party.to_dict()` and `Party.from_dict()` round-trip through JSON (version 4, with a level and JP for each job). Versions 1 to 3 load their one job level. Versions 1 and 2 load Elixir Potions as Magic Potions of the same size and count. Version 1 uses character level for job level to preserve unlocks. Loading rejects unknown IDs, invalid levels, mismatched gear, bad counts and newer versions before changing the party. No save slots or files exist yet.

## Party screen

- Roster: chat face, name, job, level, HP and MP bars with numbers, and SPECIAL or GUEST badges. Supplies below it lists each potion and throwing item and its count.
- Detail: the full-body sprite for the worn gear, face, stats, the ten slots with rarity-colored names, and learned abilities only, passives included. The detail panel shows job level. Chemists list Item under Command at job level 3 and Throw Item at 6.
- Actions: **Equip**, **Change Job** for Job Assignment (see `docs/design/jobs.md`), and **Items** for the whole stash (filters, uses, discarding; see `docs/design/items.md`). Equip and Change Job are greyed out for a guest. Focusing a greyed action shows why.

## Equipment screen

- Left: face, the sprite for the gear being looked at, the look's name, then HP, MP, Move and Jump.
- Middle: the ten slots, then ATK, DEF, MAG, RES and SPD. While an item is focused they show before → after and the change (+3 in green, -1 in red).
- Right: owned items that fit the slot. Wearable items come first, then higher level, rarer, and by name. Items above the wearer's level stay listed, greyed out, with the level in red and "Requires Lv 50." Items the job can't use stay listed too, greyed out and marked Locked, with the reason ("Squires can't wield shields."). A set piece names its set, its job and the pieces worn ("7/8 worn → 8/8"). Remove (when the slot holds something) puts the item back in the stash. Below the list: rarity, slot, level, description, bonuses and any reason it can't be worn.
- Q/E (LB/RB) moves to the previous or next member whose gear can change, skipping guests.

Rarity uses the art manifest's `rarity_accents`: Uncommon green, Rare blue, Epic purple, Legendary orange, Common plain. Names lift the accent slightly for contrast on the dark panels. One diamond pip per tier above Common, in the exact accent, means rarity never depends on color alone.

## Gear art

The preview, the party screen and the battle all draw through `CharacterArt.dressed`. The starting loadouts keep their baked outfits, and Lincs without his sword keeps his unarmed sheet. Any other combination starts from the job's uniform (no armor) and adds a generic Squire piece for each worn item, whatever its tier or rarity: helm, armor, gauntlets, greaves, boots, amulet, ring, belt, dagger, long sword or two-handed sword. Greaves (Legs) use the boot art until they get their own. The original cap, tunic, gloves, boots and Grandfather's Sword keep their own art. Wearing every Legendary piece of a set for the wearer's job swaps in the set's unique art. Portraits show the same headgear and shoulders. The face stays neutral while browsing. A member without any art gets a plain silhouette and an initial instead of a face.

## Controls

Arrows, D-pad or left stick choose. Enter, Space or gamepad A selects. Esc, gamepad B or right-click backs out one step. Q/E, PageUp/PageDown or LB/RB switch members. Hovering with the mouse moves the selection, so mouse and keys always agree. The project Input Map adds A and B to `ui_accept` and `ui_cancel` and defines `menu_prev` and `menu_next`. The pause menu shares these defaults. In battle the player can choose an input device and remap actions in Settings.

Base layout 1600 × 900. It is checked at 1280 × 720, 1280 × 800 and 2560 × 1080. Wider screens keep a centered column at most 1720 wide.

## Owner decisions (December 2026)

Odran stays out of the roster. General gear crosses jobs, and the owner sets per-item job limits while designing unique items. Level-locked items stay listed and greyed out. Grandfather's Sword can change hands. Gear art is layered: generic job pieces, plus unique art for complete Legendary sets. The reacting face is gone. Change Job opens Job Assignment (December 18).

Still open:

1. **Two Handed!** unlocks at job Lv 5, a placeholder.
2. **First-draft numbers** for Bronze (Lv 1), Iron (Lv 3), Steel (Lv 5), the Glory set (Lv 1) and the accessories. All prices are 0.
3. **Four status potions have no battle effect yet.** Anti-Poison, Wake-Up, Charm-Reversal and Remove-Slow stay greyed out until their statuses exist.

## Not built yet

Battles still build units from `data/units.json`, so gear changed here doesn't carry into a battle yet, and losses, found items, spoils and JP in battle don't carry back. Fielding the party from `Party` is the next step (`Party.unit_record` is the bridge). Also not built: save slots and files, EXP and character level-ups, Master White Knight, and status effects.
