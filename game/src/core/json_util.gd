@tool
class_name JsonUtil
extends RefCounted
## Reads and writes the JSON files in res://data and res://maps.
## Output is stable and diff-friendly: key order is kept, short containers stay on one line.

const LINE_LIMIT := 100


static func load_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("JSON file not found: %s" % path)
		return null
	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		push_error("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


static func save_file(path: String, data: Variant) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(pretty(data) + "\n")
	f.close()
	return OK


## JSON numbers load as floats. Turn whole floats back into ints so files stay tidy.
static func normalize(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			if is_finite(v) and v == floorf(v) and absf(v) < 1e15:
				return int(v)
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[str(k)] = normalize(v[k])
			return out
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY:
			var arr := []
			for x in v:
				arr.append(normalize(x))
			return arr
		TYPE_VECTOR2I:
			return [v.x, v.y]
	return v


## One-line form with readable spacing.
static func compact(v: Variant) -> String:
	v = normalize(v)
	match typeof(v):
		TYPE_DICTIONARY:
			var parts := PackedStringArray()
			for k in v:
				parts.append(JSON.stringify(k) + ": " + compact(v[k]))
			return "{" + ", ".join(parts) + "}"
		TYPE_ARRAY:
			var items := PackedStringArray()
			for x in v:
				items.append(compact(x))
			return "[" + ", ".join(items) + "]"
	return JSON.stringify(v)


static func pretty(v: Variant, indent: String = "") -> String:
	v = normalize(v)
	var is_container := typeof(v) == TYPE_DICTIONARY or typeof(v) == TYPE_ARRAY
	if not is_container:
		return JSON.stringify(v)
	if v.is_empty():
		return "{}" if typeof(v) == TYPE_DICTIONARY else "[]"
	if indent != "":
		var one_line := compact(v)
		if indent.length() + one_line.length() <= LINE_LIMIT:
			return one_line
	var inner := indent + "  "
	var parts := PackedStringArray()
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			parts.append(inner + JSON.stringify(k) + ": " + pretty(v[k], inner))
		return "{\n" + ",\n".join(parts) + "\n" + indent + "}"
	for x in v:
		parts.append(inner + pretty(x, inner))
	return "[\n" + ",\n".join(parts) + "\n" + indent + "]"
