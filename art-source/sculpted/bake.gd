extends SceneTree
## Pack local vertex streams and sockets into one compressed, exportable Godot resource.
## The channels used by each piece are its cache dependencies at dress time.

const OUTPUT := "res://art/sculpted/figures.res"
const STRIDE := 13  # position, normal, colour, dye, finish, eye feature, eye corner


func _init() -> void:
	var directory := OS.get_cmdline_user_args()[0]
	var library := Resource.new()
	var kits := {}
	for file in DirAccess.get_files_at(directory):
		var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(file)))
		for key: String in kit.joints:
			kit.joints[key][1] = _point(kit.joints[key][1])
		for key: String in kit.sockets:
			kit.sockets[key] = _point(kit.sockets[key])
		for key: String in kit.get("frames", {}):
			var f: Array = kit.frames[key]
			kit.frames[key] = Transform3D(Basis(_point(f[1]), _point(f[2]), _point(f[3])), _point(f[0]))
		for key: String in kit.pieces:
			kit.pieces[key] = _piece(kit.id + "/" + key, kit.pieces[key])
		kits[kit.id] = kit
	library.set_meta("kits", kits)
	var err := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error(error_string(err))
	quit(err)


func _point(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _piece(key: String, raw: Array) -> Dictionary:
	var values := Marshalls.base64_to_raw(raw[0]).to_float32_array()
	var indices := Marshalls.base64_to_raw(raw[1]).to_int32_array()
	var xyz := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var eyes := PackedVector2Array()
	var dyes := PackedByteArray()
	var channels := PackedByteArray()
	for i in range(0, values.size(), STRIDE):
		xyz.append(Vector3(values[i], values[i + 1], values[i + 2]))
		normals.append(Vector3(values[i + 3], values[i + 4], values[i + 5]))
		var dye := int(values[i + 9])
		if dye != 0 and dye not in channels:
			channels.append(dye)
		dyes.append(dye)
		var base := 255.0 if dye == 0 else 128.0
		colors.append(Color(values[i + 6] / base, values[i + 7] / base, values[i + 8] / base, values[i + 10] / 2.0))
		# Eye controls: the feature tag and the position from inner to outer corner.
		eyes.append(Vector2(values[i + 11], values[i + 12]))
	return {"key": key, "xyz": xyz, "normals": normals, "indices": indices, "colors": colors,
		"eyes": eyes, "dyes": dyes, "channels": channels}
