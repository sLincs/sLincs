extends SceneTree
## Validate raw dimensions before BattleMap.from_dict can pad or clamp the data.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		printerr("Expected zero or one map path.")
		quit(2)
		return
	var paths := GameData.list_maps() if args.is_empty() else args
	if paths.is_empty():
		printerr("No maps found in res://maps.")
		quit(1)
		return
	var db := GameData.load_all()
	var players := 0
	for unit: Dictionary in db.table("units").values():
		if unit.get("team") == "player":
			players += 1
	var failed := false
	for path in paths:
		var message := _check(path, db, players)
		if not message.is_empty():
			printerr("%s — %s" % [path, message])
			failed = true
	quit(1 if failed else 0)


func _number(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and value >= low and value <= high and value == floor(value)


func _cell(value: Variant, width: int, depth: int) -> bool:
	return value is Array and value.size() == 2 and _number(value[0], 0, width - 1) and _number(value[1], 0, depth - 1)


func _check(path: String, db: GameData, players: int) -> String:
	if not FileAccess.file_exists(path):
		return "Missing map"
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return "Line %d — %s" % [json.get_error_line(), json.get_error_message()]
	if not json.data is Dictionary:
		return "Expected a map object"
	var raw: Dictionary = json.data
	for field in ["width", "depth"]:
		if not _number(raw.get(field), 1, BattleMap.MAX_SIZE):
			return "Invalid %s" % field
	var width := int(raw.width)
	var depth := int(raw.depth)
	for field in ["heights", "terrain", "player_spawns", "enemies"]:
		if not raw.get(field) is Array:
			return "Missing or malformed %s array" % field
	if raw.heights.size() != depth or raw.terrain.size() != depth:
		return "Expected %d rows of heights and terrain" % depth
	for z in depth:
		var row: Variant = raw.heights[z]
		var terrain: Variant = raw.terrain[z]
		if not row is Array or row.size() != width:
			return "Height row %d needs %d entries" % [z, width]
		if not terrain is String or terrain.length() != width:
			return "Terrain row %d needs %d characters" % [z, width]
		for x in width:
			if not _number(row[x], 0, BattleMap.MAX_HEIGHT):
				return "Invalid height at (%d, %d)" % [x, z]
	for spawn in raw.player_spawns:
		if not _cell(spawn, width, depth):
			return "Invalid player cell %s" % [spawn]
	for enemy in raw.enemies:
		if not enemy is Dictionary or not enemy.get("unit") is String or not _cell(enemy.get("cell"), width, depth):
			return "Invalid enemy record %s" % [enemy]
		var unit := db.get_record("units", enemy.unit)
		if not unit.is_empty() and unit.get("team") != "enemy":
			print("Review %s — %s is assigned to the opposing side" % [path, enemy.unit])
	var map := BattleMap.from_dict(raw)
	var errors := map.validate(db)
	if not errors.is_empty():
		return ", ".join(errors)
	if players > map.player_spawns.size():
		print("Review %s — only %d of %d players can deploy" % [path, map.player_spawns.size(), players])
	print("OK %s — %d × %d, %d player cells, %d enemies" % [path, width, depth, map.player_spawns.size(), map.enemies.size()])
	return ""
