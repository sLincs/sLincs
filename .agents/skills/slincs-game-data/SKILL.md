---
name: slincs-game-data
description: Add or balance sLincs jobs, abilities, equipment, rarity, unit stats and party records. Use when editing gameplay JSON or connecting appearance metadata to gameplay.
---
# Gameplay content

Identify the owner of the record first. `game/art/squires/party.json` feeds the art preview. `game/data/{jobs,abilities,items,units,terrain}.json` feed Game Data and battles. Lincs's art ID and the prototype unit Rhen are distinct. Map identities explicitly before replacing a live roster.

## Safe content changes

1. Read the neighboring record and `game/src/core/game_data.gd`. Use stable lowercase snake_case IDs. A terrain ID is a single character other than a space or period.
2. Follow references from jobs to abilities, units to jobs and equipment, and maps to enemy unit IDs. Player spawns consume player units in table iteration order up to the number of available spawn cells. Check which units will appear.
3. For a new field, update `GameData.SCHEMA` with its typed default and populate existing records. Add applicable `REFS` or `ENUMS`. Test editing, saving, reloading and rejecting a bad value. A field in an art manifest has no automatic effect on a battle.
4. Trace effective stats through `BattleUnit.from_data`. Job growth and rounding occur before flat item bonuses. Inspect move, jump and abilities separately. Check a representative build in Balance Lab.

## Equipment design

Keep the five tiers in order — Common, Uncommon, Rare, Epic, Legendary. Item level and rarity are separate. A general item can cross jobs. For job-bound equipment, test a valid and invalid wearer and a job transition when that behavior is in scope.

The art manifest uses null for an unrestricted job and includes body and wrists slots. Check the current gameplay schema before importing. Its initial slot enum is weapon, armor, accessory and consumable. A plain job reference also rejects null. Decide the slot mapping and optional-reference representation deliberately, then validate them. The initial stat builder adds every listed item, so enforce restrictions at the actual equip or load boundary.

For hand-edited JSON, `scripts/format-data.sh` rewrites all tables and maps. Check existing edits first and isolate the formatter if unrelated files are dirty. Run `scripts/test.sh --only=content`, inspect the affected builds and review the diff.
