@tool
class_name SaveGame
extends RefCounted
## Five save slots for the journey. The world map's town menu saves in large towns only
## (WorldTravel.save_problem) and loads anywhere. The title screen loads too.
##
## One JSON file per slot: {"version", "saved_at" (Unix seconds), "journey": WorldTravel.to_dict()}.
## A write goes to slot_N.json.tmp and must read back before it replaces the slot. The last good
## file moves to slot_N.json.bak first, and reading falls back to it, so a crash or bad write
## never destroys the last good save. Bump VERSION, and migrate, when older code can't read a file.

const VERSION := 1
const SLOTS := 5

static var folder := "user://saves"  # tests point this at a scratch folder


static func path(slot: int) -> String:
	return "%s/slot_%d.json" % [folder, slot]


## {"slot", "status"}. "empty" has no file. "damaged" has files that don't load. "ok" adds
## "journey" (a WorldTravel), "saved_at" and "backup" (true when only the .bak copy loaded).
static func read(db: GameData, slot: int) -> Dictionary:
	var info := {"slot": slot, "status": "empty"}
	var file := path(slot)
	for candidate: String in [file, file + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		info.status = "damaged"
		var loaded := _load(db, candidate)
		if not loaded.is_empty():
			loaded.merge({"slot": slot, "status": "ok", "backup": candidate != file})
			return loaded
	return info


static func slots(db: GameData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in range(1, SLOTS + 1):
		out.append(read(db, slot))
	return out


## The most recently saved slot that loads, or {} when there is none. Continue picks it.
static func latest(db: GameData) -> Dictionary:
	var best := {}
	for info in slots(db):
		if info.status == "ok" and (best.is_empty() or info.saved_at > best.saved_at):
			best = info
	return best


## OK, or why nothing changed. Refuses journeys that can't save here (WorldTravel.save_problem).
static func write(db: GameData, slot: int, journey: WorldTravel) -> Error:
	if slot < 1 or slot > SLOTS or journey.save_problem() != "":
		return ERR_UNAVAILABLE
	var err := DirAccess.make_dir_recursive_absolute(folder)
	if err != OK:
		return err
	var file := path(slot)
	var tmp := file + ".tmp"
	var out := FileAccess.open(tmp, FileAccess.WRITE)
	if out == null:
		return FileAccess.get_open_error()
	var data := {"version": VERSION, "saved_at": int(Time.get_unix_time_from_system()), "journey": journey.to_dict()}
	var written := out.store_string(JSON.stringify(data, "\t") + "\n")
	out.close()
	if not written or _load(db, tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	# Keep the last readable copy, even when the current file is damaged.
	var keep := FileAccess.file_exists(file) and not _load(db, file).is_empty()
	if keep:
		err = DirAccess.rename_absolute(file, file + ".bak")
		if err != OK:
			return err
	err = DirAccess.rename_absolute(tmp, file)
	if err != OK and keep:
		DirAccess.rename_absolute(file + ".bak", file)
	return err


## Why data can't load as a save. Empty means it loads.
static func validate(db: GameData, data: Variant) -> PackedStringArray:
	if not data is Dictionary:
		return PackedStringArray(["expected an object"])
	var errors := PackedStringArray()
	var version: Variant = data.get("version")
	if not WorldTravel._whole(version) or version < 1:
		errors.append("version: expected a whole number")
	elif version > VERSION:
		errors.append("version %d is newer than this game reads (%d)" % [version, VERSION])
	if not WorldTravel._whole(data.get("saved_at")) or data.get("saved_at") < 0:
		errors.append("saved_at: expected Unix seconds")
	errors.append_array(WorldTravel.validate_dict(db, data.get("journey")))
	return errors


static func _load(db: GameData, file: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK:
		push_warning("%s: not JSON (line %d)" % [file, json.get_error_line()])
		return {}
	var errors := validate(db, json.data)
	if not errors.is_empty():
		push_warning("%s: %s" % [file, "; ".join(errors)])
		return {}
	return {"journey": WorldTravel.from_dict(db, json.data.journey), "saved_at": int(json.data.saved_at)}


# --- slot summaries --------------------------------------------------------

## "1:05" from seconds: hours and minutes, the way the slot list shows play time.
static func clock(seconds: int) -> String:
	return "%d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60]


## "Dec 19, 2026  20:15" in the player's time zone.
static func when(unix: int) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var t := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s %d, %d  %02d:%02d" % [months[t.month - 1], t.day, t.year, t.hour, t.minute]
