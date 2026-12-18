extends SceneTree
## Rewrites every data, map, battle and dev sample JSON file in canonical form (same output as the
## editor tools).
## godot --headless --path game -s res://cli/format_data.gd


func _initialize() -> void:
	var paths := GameData.list_maps()
	paths.append_array(GameData.list_battles())
	paths.append_array(GameData.list_maps("res://dev"))
	for t in GameData.TABLES:
		paths.append("%s/%s.json" % [GameData.DATA_DIR, t])
	var changed := 0
	for path in paths:
		var data: Variant = JsonUtil.load_file(path)
		if data == null:
			printerr("skipped (parse error): ", path)
			continue
		var text := JsonUtil.pretty(data) + "\n"
		if FileAccess.get_file_as_string(path) != text:
			JsonUtil.save_file(path, data)
			print("formatted ", path)
			changed += 1
	print("%d file(s) changed" % changed)
	quit()
