extends SceneTree
## Inspect the imported Stage 1 walk resources without changing any assets.

const ROOT := "res://art/squires/"
const DIRS := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const ROWS := [0, 1, 0, 2]
const CELL := Vector2i(160, 224)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var party: Variant = JsonUtil.load_file(ROOT + "party.json")
	if args.size() > 1 or not party is Dictionary or not party.get("characters") is Array:
		printerr("Expected the sLincs party manifest and at most one character ID.")
		quit(2)
		return
	var seen := {}
	var checked := 0
	var failed := false
	for unit in party.characters:
		if not unit is Dictionary or not unit.get("id") is String or not unit.get("frames") is Array:
			printerr("Malformed character entry")
			failed = true
			continue
		if not args.is_empty() and args[0] != unit.id:
			continue
		var count: int = unit.frames.size()
		if count == 0 or unit.get("outfits", []).size() != count or unit.get("faces", []).size() != count or seen.has(unit.id):
			printerr("Expected a unique character with matching frames, outfits and faces for ", unit.id)
			failed = true
			continue
		var files := {}
		for file in unit.frames:
			files[file] = true
		if files.size() != count:
			printerr("Duplicate walk for ", unit.id)
			failed = true
			continue
		seen[unit.id] = true
		for file in unit.frames:
			if not file is String or file.get_file() != file or not file.ends_with(".tres"):
				printerr("Expected a SpriteFrames filename for ", unit.id)
				failed = true
				continue
			var error := _audit(file)
			if not error.is_empty():
				printerr(file, " — ", error)
				failed = true
			else:
				print("OK ", file)
				checked += DIRS.size()
	if seen.is_empty():
		printerr("No matching characters in party.json")
		failed = true
	var noun := "character" if seen.size() == 1 else "characters"
	print("Verified %d directional clips for %d %s" % [checked, seen.size(), noun])
	quit(1 if failed else 0)


func _audit(file: String) -> String:
	var path := ROOT + "frames/" + file
	if not ResourceLoader.exists(path):
		return "Missing resource"
	var clips := load(path) as SpriteFrames
	if clips == null:
		return "Expected SpriteFrames"
	var atlas_path := ROOT + "atlas/" + file.get_basename() + ".png"
	var sheet: Image
	for col in DIRS.size():
		var direction: String = DIRS[col]
		if not clips.has_animation(direction) or clips.get_frame_count(direction) != ROWS.size():
			return "%s needs four frames" % direction
		if not clips.get_animation_loop(direction) or not is_equal_approx(clips.get_animation_speed(direction), 7.0):
			return "%s should loop at 7 fps" % direction
		var first_contact: Image
		for beat in ROWS.size():
			var pose := clips.get_frame_texture(direction, beat) as AtlasTexture
			var expected := Rect2i(Vector2i(col, ROWS[beat]) * CELL, CELL)
			if pose == null or pose.atlas == null or pose.atlas.resource_path != atlas_path:
				return "%s beat %d needs %s" % [direction, beat, atlas_path]
			if pose.region != Rect2(expected) or not pose.filter_clip:
				return "%s beat %d needs clipped region %s" % [direction, beat, expected]
			if sheet == null:
				sheet = pose.atlas.get_image()
				if sheet == null or sheet.get_size() != Vector2i(1280, 672):
					return "Expected a readable 1280 × 672 atlas"
			if beat == 2:
				continue
			var image := sheet.get_region(expected)
			var body := image.get_used_rect()
			if body.size.y < CELL.y / 2 or body.position.x <= 0 or body.end.x >= CELL.x or body.position.y <= 0 or absi(body.end.y - 220) > 2:
				return "%s beat %d has suspect crop or baseline %s" % [direction, beat, body]
			if beat == 1:
				first_contact = image
			if beat == 3 and first_contact.get_data() == image.get_data():
				return "%s has duplicate contact poses" % direction
	return ""
