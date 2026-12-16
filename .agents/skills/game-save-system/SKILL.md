---
name: game-save-system
description: Design and implement game save and load. Covers versioned save data, migrations between versions, slots, autosave, settings files, safe writes and round-trip tests. Use when adding persistence or changing anything a save stores, such as the party, inventory, story flags or progress.
---
# Save and load

## Shape

- Save only state that can't be rebuilt from content data: party roster and levels, equipment, inventory, gold, story flags, progress and settings. Refer to content by stable ID, never by array index or display name.
- Use one top-level object, for example `{"version": 3, "saved_at": "...", "playtime_s": 1234, "game": {...}}`. Bump `version` on any change older code can't read.
- Godot's JSON parser returns every number as a float. Cast counts and levels back with `int()` on load. Store 64-bit values such as RNG `seed` and `state` as decimal strings, because floats lose precision past 2^53. When restoring, set `seed` first, then `state`: setting `seed` resets the state.
- Write JSON (or `ConfigFile` for settings) under `user://`. Don't use `ResourceSaver` and `.tres` for files a player can edit or share, because loading a resource can run embedded scripts.
- Start by saving only between battles. A mid-battle save must capture the full battle state, including RNG state. Plan for that explicitly if the design needs it.

## Write safely

- Serialize to text and write `slot_1.json.tmp`. Check that the file opened and `store_string()` returned true, then read it back and parse it. Only then rename the current file to `slot_1.json.bak` and the temp file to `slot_1.json`, checking each rename's `Error`. A crash or bad write never destroys the last good save.
- If the main file fails to load or validate, offer the `.bak` copy.
- Validate before applying: required keys, types and known IDs. On failure, show a clear message and leave the running game untouched.
- Autosave at safe points, such as after a battle or before a story choice. Never autosave over the player's only manual slot.

## Migrations

- Write one small pure function per version step (v1→v2, v2→v3). Loading runs every step from the file's version up to the current one.
- When content IDs are renamed or removed, map old to new in the migration. Drop unknown entries with a logged warning instead of crashing.
- Keep a fixture save from every released version under `tests/fixtures/saves/`. Test that each one loads and migrates.

## Tests

- Round trip: build a state, save, load and compare. Include an empty inventory, maximum values and non-ASCII names.
- Corruption: a truncated file, wrong types and a future version must all be refused gracefully.
- Determinism: loading a save and replaying the same inputs and seed gives the same result.

## Player experience

Show slot summaries (chapter, playtime, party leader, time saved). Confirm overwrites and deletes. Show a visible saving indicator.
