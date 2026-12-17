---
name: slincs-game-data
description: Add or balance sLincs jobs, abilities, equipment, rarity, unit stats and party records. Use when editing gameplay JSON or connecting appearance metadata to gameplay.
---
# Gameplay content

Identify the owner of the record first. `game/art/squires/party.json` feeds the Squires preview and battle sprites and faces; each character's `unit_id` names its gameplay unit. `game/data/{jobs,abilities,items,units,terrain}.json` feed Game Data and battles. `game/battles/*.json` hold story battles: party, shared inventory, damage rules and events. Art IDs (`sq01`…) and gameplay unit IDs (`lincs`, `imani`, `pip`, `lys`) differ. The hero is Lincs (art `sq01`); the prototype unit `rhen` is someone else. Map identities explicitly before replacing a live roster.

## Safe content changes

1. Read the neighboring record and `game/src/core/game_data.gd`. Use stable lowercase snake_case IDs. A terrain ID is a single character other than a space or period.
2. Follow references from jobs to abilities (`abilities` and the basic `attack`), units to jobs and equipment, items to abilities, and maps to enemy unit IDs. A plain map skirmish fills player spawns with player units in table order. A battle file names its `party` instead. Check which units will appear.
3. For a new field, update `GameData.SCHEMA` with its typed default and populate existing records. Add applicable `REFS`, `ENUMS` or `OPTIONAL_REFS` (an empty string means none). Test editing, saving, reloading and rejecting a bad value. A field in an art manifest has no automatic effect on a battle.
4. Trace effective stats through `BattleUnit.from_data`. Job growth and rounding occur before flat item bonuses. A unit knows the job abilities whose `unlock_level` is at most its level. Menus list only learned skills (ability `menu`: `skill` or `shield`) and owned items. `special` units can't be swapped and their death is game over. `ai_controlled` allies are played by `BattleAI`. Check a representative build in Balance Lab.

## Equipment design

Keep the five tiers in order: Common, Uncommon, Rare, Epic, Legendary (`rarity`). Item level and rarity are separate. A general item can cross jobs. For job-bound equipment, test a valid and invalid wearer and a job transition when that behavior is in scope.

Slots are weapon, shield, head, armor, hands, feet, accessory and consumable. The art manifest uses null for an unrestricted job and has body and wrists slots. A plain job reference rejects null. Map art slots onto gameplay slots deliberately, then validate them. The stat builder adds every listed item, so enforce restrictions at the actual equip or load boundary. A consumable needs an `ability` before it can be used in battle.

For hand-edited JSON, `scripts/format-data.sh` rewrites all tables, maps and battles. Check existing edits first and isolate the formatter if unrelated files are dirty. Run `scripts/test.sh --only=content`, inspect the affected builds and review the diff.
