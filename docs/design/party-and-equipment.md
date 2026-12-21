# Party and equipment screens

Between battles the player manages the roster and changes gear. Open both screens with `scripts/play.sh party`, or open `game/scenes/party.tscn` in the editor and press F6. They load the opening roster (the four Squires) and the opening battle's stash. Add `--sample` for the dev stash with 1,250 GP and 3 QP or `--no-stash` to clear the stash.

![Party screen](../screenshots/party.png)

![Equipment screen](../screenshots/equipment.png)

Files: rules in `game/src/core/party.gd`, screens in `game/src/party/` (`party_screen.gd`, `equip_screen.gd`, `job_screen.gd`, `items_screen.gd`, shared look in `menu_style.gd` and `party_backdrop.gdshader`), starting stash in `game/battles/opening_ambush.json`, sets in `game/data/equipment_sets.json`, sample stash in `game/dev/sample_party.json`. Tests: `game/tests/test_party.gd` (rules) and `game/tests/test_party_screen.gd` (screens, keys, preview). [Inventory](items.md) covers item filters, uses and discarding.

## Rules

- **Roster.** Members join from `data/units.json` with their starting job, character level, job level and gear. Character level runs from 1 to 99, job level from 1 to 10. Character level governs stat growth and equipment requirements. Job level unlocks the current job’s abilities. Each member keeps a level and JP for every job they take (see `docs/design/jobs.md`). Nobody joins twice.
- **Shared stash.** One inventory for the whole party: item id and count. Equipping takes the item out of the stash. Whatever the slot held goes back in.
- **Equip checks.** Ten gear slots: Weapon, Shield, Head, Chest, Gloves, Legs, Boots, Necklace, Ring and Belt (ids `weapon`, `shield`, `head`, `armor`, `hands`, `legs`, `feet`, `amulet`, `ring`, `belt`). Greaves go on the Legs, boots on the feet. An item must be in the stash, go in that slot, have a level no higher than the wearer's and suit the wearer's job. Potions and throwing items can't be worn. A refusal changes nothing and gives the reason the screen shows.
- **Job rules.** An item's `jobs` limits who can wear it; empty means general gear for every job. A job's `weapons` lists the weapon types it wields (empty: any), `shields` allows shields and `books` allows an off-hand book. Monks use fists alone and cannot equip weapons or shields. A weapon's `attack`, when set, replaces the job's Attack while it is held (guns and bows shoot from range). A learned passive with a `weapon_class` adds a type. Squires wield daggers and long swords, never shields, and great swords once they learn Two Handed! (job Lv 5).
- **Item types.** Every weapon and off-hand item names its type (`weapon_class`) and its hands (`hands`: `one_hand`, `two_handed` or `off_hand`). The Equip and Inventory screens show both, such as "Two-Handed · Staff". `GameData.WEAPON_HANDS` fixes the hands for each type and validation holds every item to it. One hand: dagger, short sword, long sword, crossbow, pistol, wand, polearm. Two-handed: great sword, short bow, long bow, rifle, staff, scepter, tome, great-axe. Off-hand (Shield slot): shield, book.
- **Accuracy and evade.** ACC and EVA come from the job plus gear and don't grow with level. Against an attack that can be dodged, the dodge chance is the ability's dodge + the target's EVA − the attacker's ACC, cut for side and back attacks, at most 80%. Evasive jobs: Thief 10, Ninja 15, Assassin 15, Samurai 20, Brawler, Lancer and Ranger 5. Accurate jobs: Chemist and Fletcher 5, Archer and Ranger 10, Gunslinger 15, Samurai, Assassin and Lancer 5. Swift Boots add EVA 5.
- **Hands.** A two-handed weapon leaves nothing in the off hand, and so does a pistol (`GameData.FREE_HAND`): it keeps the other hand empty. An off-hand book needs a wand in the main hand (`GameData.BOOK_PAIRS`). The newest choice wins: equipping a two-handed weapon or a pistol sends the off-hand item to the stash, equipping an off-hand item sends a two-handed weapon or pistol to the stash, and swapping or removing the wand puts its book away too. Chemists hold a pistol or a rifle; Wizards and White Mages a staff, or a wand with an optional book; Priests a scepter; Time Casters a staff. None of them carries a shield. Saves from before party version 7 load with any gear these rules refuse moved to the stash.
- **Dual wield.** A learned passive with `dual_wield` lets the shield slot hold a one-handed weapon (the off hand). Both weapons add their ATK. The Equip screen lists weapons for that slot once it is learned. In `units.json`, a second weapon in `equipment` goes in the off hand.
- **Armor weight.** Body armor carries an `armor_class`: light (Cloth Tunic, Leather Vest), medium (Chain Coat, Dawnsworn Plate) heavy (Bronze, Iron, Steel and Glory armor) or extra heavy (Warden Plate, exclusive to Wardens). A job's `armor` is the heaviest it wears (default heavy). Pieces without a weight fit every job.
- **Equipment sets.** A set names one job and its pieces. Every piece is Legendary, belongs to one set and needs the set's job. Lincs' Un-obtainable Glory is the Squire set: eight Lv 1 pieces.
- **Special weapons change hands.** Grandfather's Sword can be taken off and handed to another Squire.
- **Guests.** Odran fights under AI control but isn't in the roster. A guest added to a roster explicitly keeps story-locked gear.
- **Stats.** Job base stats grow with level, then gear adds flat bonuses. The screens get every number from the same code a battle uses (`BattleUnit.from_record`), so the menu and the battle always agree.
- **Comparison.** Before anything is worn, the screen shows each stat before and after, with the change.
- **Perishing.** A member who perishes leaves the roster for good. The gear they wore goes with them and doesn't return to the stash.
- **Recovery.** HP and MP aren't kept between battles. Victory restores every survivor, so the roster always shows full HP and MP.
- **GP and Quest Points (QP)** belong to the whole party. The opening battle defaults to zero for both. Start files can set `gp` and `qp` independently to nonnegative whole numbers. There are no rewards or purchases using them yet.
- **Saving.** `Party.to_dict()` and `Party.from_dict()` round-trip through JSON. Version 6 migrates retired jobs and returns incompatible gear to the stash. Version 5 stores `gp` and `qp` alongside the roster and stash. Versions 1 to 4 start both at zero. Version 4 introduced separate levels and JP per job. Versions 1 to 3 load their one job level. Versions 1 and 2 load Elixir Potions as Magic Potions of the same size and count. Version 1 uses character level for job level to preserve unlocks. Loading rejects unknown IDs, invalid levels, mismatched gear, bad counts and newer versions before changing the party.

## Party menu

The header keeps GP, QP and the unit and stash counts visible when switching tabs.

- **Units** shows each member wearing their gear. A floating gauntlet and gold tile mark the selection. The card below shows the portrait, badges, character and job levels, JP, HP, MP and stats. Select a unit to inspect gear, stats and learned abilities, including passives. Chemists see Item under Command at job level 3 and Throw Item at 6. **Equip** and **Change Job** open equipment and [Job Assignment](jobs.md). Guests see both disabled with a reason.
- **Inventory** opens the shared stash. Switching away cancels a pending discard. Coming back restores the filter and item, or the nearest row if the item has left the stash. `scripts/play.sh items` opens this tab directly.
- **Chronicle** is disabled until story progression is available.
- **Options** uses the battle pause menu’s settings editor. Apply saves preferences and Cancel discards edits. Changes stay in the draft while switching tabs. Open directly with `scripts/play.sh party --options`.

## Equipment screen

- Left: face, the sprite for the gear being looked at, the look's name, then HP, MP, Move and Jump.
- Middle: the ten slots, then ATK, DEF, MAG, RES and SPD. While an item is focused they show before → after and the change (+3 in green, -1 in red).
- Right: owned items that fit the slot. Wearable items come first, then higher level, rarer, and by name. Items above the wearer's level stay listed, greyed out, with the level in red and "Requires Lv 50." Items the job can't use stay listed too, greyed out and marked Locked, with the reason ("Squires can't wield shields."). A set piece names its set, its job and the pieces worn ("7/8 worn → 8/8"). Remove (when the slot holds something) puts the item back in the stash. Below the list: rarity, type (hands and weapon type for held items), level, description, bonuses and any reason it can't be worn.
- Q/E (LB/RB) moves to the previous or next member whose gear can change, skipping guests.

Rarity uses the art manifest's `rarity_accents`: Uncommon green, Rare blue, Epic purple, Legendary orange, Common plain. Names lift the accent slightly for contrast on the dark panels. One diamond pip per tier above Common, in the exact accent, means rarity never depends on color alone.

## Gear art

Battle models in `game/src/battle/models/` read the current job and equipment directly. Battle dialogue borrows the head and shoulders from the same 3D outfit. The preview and the party screen draw through `CharacterArt.dressed`. The starting loadouts keep their baked outfits, and Lincs without his sword keeps his unarmed sheet. Any other combination starts from the job's uniform (no armor) and adds a generic Squire piece for each worn item, whatever its tier or rarity: helm, armor, gauntlets, greaves, boots, amulet, ring, belt, dagger, long sword or great sword. Greaves (Legs) use the boot art until they get their own. The original cap, tunic, gloves, boots and Grandfather's Sword keep their own art. Wearing every Legendary piece of a set for the wearer's job swaps in the set's unique art. Portraits show the same headgear and shoulders. The face stays neutral while browsing. A member without any art gets a plain silhouette and an initial instead of a face.

## Controls

Click a tab or press Tab/Shift+Tab or RT/LT to cycle through available tabs. The Units tab remembers the selected member and whether their details were open. Equipment and Job Assignment take over the screen until you back out.

Arrows, D-pad or left stick choose. Hover to select with the mouse. Enter, Space or gamepad A opens the selection. Esc, gamepad B or right-click backs out one step. Q/E, PageUp/PageDown or LB/RB switch members, inventory filters or settings pages. The Input Map defines `tab_prev`, `tab_next`, `menu_prev` and `menu_next`. Battle bindings can be changed independently in Options.

Base layout 1600 × 900. It is checked at 1280 × 720, 1280 × 800 and 2560 × 1080. Wider screens keep a centered column at most 1720 wide.

## Owner decisions (December 2026)

Odran stays out of the roster. General gear crosses jobs, and the owner sets per-item job limits while designing unique items. Level-locked items stay listed and greyed out. Grandfather's Sword can change hands. Gear art is layered: generic job pieces, plus unique art for complete Legendary sets. The reacting face is gone. Change Job opens Job Assignment (December 18).

Still open:

1. **Two Handed!** unlocks at job Lv 5, a placeholder.
2. **First-draft numbers** for Bronze (Lv 1), Iron (Lv 3), Steel (Lv 5), the Glory set (Lv 1) and the accessories. All prices are 0.
3. **Four status potions have no battle effect yet.** Anti-Poison, Wake-Up, Charm-Reversal and Remove-Slow stay greyed out until their statuses exist.

## Not built yet

[World map](world-map.md) battles after the opening field the current party. Losses, found items, spoils and JP carry back on victory. Road wins also grant a character level every three victories as a draft rule. Standalone party and battle launches still use separate starting rosters. EXP and Master White Knight remain future work.
