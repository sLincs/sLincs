@tool
extends HSplitContainer
## Form editor for data/*.json (terrain, jobs, abilities, items, units).
## Fields come from GameData.SCHEMA; references and enums get dropdowns.
## Extra fields found in a record are kept and shown too.

signal data_saved

var db: GameData
var _table := ""
var _record_id := ""
var _dirty_tables := {}

var _table_select := OptionButton.new()
var _filter := LineEdit.new()
var _list := ItemList.new()
var _id_edit := LineEdit.new()
var _title := Label.new()
var _form := GridContainer.new()
var _problems := RichTextLabel.new()
var _save_button := Button.new()
var _confirm := ConfirmationDialog.new()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	db = GameData.load_all()
	_build_ui()
	for t in GameData.TABLES:
		_table_select.add_item(t)
	_select_table(GameData.TABLES[0])


func _build_ui() -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 240
	add_child(left)
	_table_select.item_selected.connect(func(i: int) -> void: _select_table(_table_select.get_item_text(i)))
	left.add_child(_table_select)
	_filter.placeholder_text = "Filter…"
	_filter.text_changed.connect(func(_t: String) -> void: _refresh_list())
	left.add_child(_filter)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i: int) -> void: _select_record(_list.get_item_metadata(i)))
	left.add_child(_list)
	_id_edit.placeholder_text = "record_id"
	left.add_child(_id_edit)
	var buttons := HFlowContainer.new()
	left.add_child(buttons)
	_button(buttons, "Add", _add_record)
	_button(buttons, "Copy", _duplicate_record)
	_button(buttons, "Rename", _rename_record)
	_button(buttons, "Delete", func() -> void:
		if _record_id != "":
			_confirm.dialog_text = "Delete %s.%s?" % [_table, _record_id]
			_confirm.popup_centered())
	_confirm.confirmed.connect(_delete_record)
	add_child(_confirm)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	var top := HBoxContainer.new()
	right.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 18)
	top.add_child(_title)
	_save_button.text = "Save All"
	_save_button.pressed.connect(_save_all)
	top.add_child(_save_button)
	_button(top, "Validate", _validate)
	_button(top, "Reload", func() -> void:
		db = GameData.load_all()
		_dirty_tables.clear()
		_select_table(_table))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	_form.columns = 2
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_form)
	_problems.custom_minimum_size.y = 110
	_problems.bbcode_enabled = true
	_problems.scroll_following = true
	right.add_child(_problems)


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)


# --- selection -------------------------------------------------------------

func _select_table(t: String) -> void:
	_table = t
	_record_id = ""
	_refresh_list()
	if _list.item_count > 0:
		_list.select(0)
		_select_record(_list.get_item_metadata(0))
	else:
		_build_form()


func _refresh_list() -> void:
	_list.clear()
	var f := _filter.text.strip_edges().to_lower()
	for id in db.table(_table):
		var rec: Dictionary = db.table(_table)[id]
		var label := "%s  —  %s" % [id, rec.get("name", "")]
		if f != "" and not f in label.to_lower():
			continue
		_list.add_item(label)
		_list.set_item_metadata(_list.item_count - 1, id)
		if id == _record_id:
			_list.select(_list.item_count - 1)


func _select_record(id: String) -> void:
	_record_id = id
	_id_edit.text = id
	_build_form()


func _mark_dirty() -> void:
	_dirty_tables[_table] = true
	_save_button.text = "Save All *"


# --- form ------------------------------------------------------------------

func _build_form() -> void:
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	var rec: Dictionary = db.table(_table).get(_record_id, {})
	_title.text = "%s / %s" % [_table, _record_id] if _record_id != "" else "%s (empty)" % _table
	if rec.is_empty():
		return
	var schema: Dictionary = GameData.SCHEMA.get(_table, {})
	var fields: Array = schema.keys()
	for k in rec:
		if not k in fields:
			fields.append(k)
	for field in fields:
		if not rec.has(field):
			rec[field] = schema[field] if not schema[field] is Array else schema[field].duplicate()
			_mark_dirty()
		var label := Label.new()
		label.text = field
		label.tooltip_text = "" if schema.has(field) else "Not in GameData.SCHEMA (kept as-is)"
		_form.add_child(label)
		var editor := _field_editor(rec, field, schema.get(field))
		editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_form.add_child(editor)


func _field_editor(rec: Dictionary, field: String, fallback: Variant) -> Control:
	var value: Variant = rec[field]
	var enums: Dictionary = GameData.ENUMS.get(_table, {})
	var refs: Dictionary = GameData.REFS.get(_table, {})
	if enums.has(field) and value is Array:
		return _id_list(rec, field, enums[field])
	if enums.has(field):
		return _choice(rec, field, enums[field], false)
	if refs.has(field) and value is String:
		var ids: Array = db.table(refs[field]).keys()
		if GameData.is_optional_ref(_table, field):
			ids.push_front("")
		return _choice(rec, field, ids, true)
	if refs.has(field) and value is Array:
		return _id_list(rec, field, db.table(refs[field]).keys())
	match typeof(value):
		TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = value
			cb.toggled.connect(func(on: bool) -> void:
				rec[field] = on
				_mark_dirty())
			return cb
		TYPE_INT, TYPE_FLOAT:
			var spin := SpinBox.new()
			var is_float: bool = typeof(fallback) == TYPE_FLOAT or (typeof(value) == TYPE_FLOAT and value != floorf(value))
			spin.step = 0.05 if is_float else 1.0
			spin.min_value = -9999
			spin.max_value = 99999
			spin.allow_greater = true
			spin.allow_lesser = true
			spin.value = value
			spin.value_changed.connect(func(v: float) -> void:
				rec[field] = v if is_float else int(v)
				_mark_dirty())
			return spin
		TYPE_STRING:
			if field == "color":
				var picker := ColorPickerButton.new()
				picker.color = Color.from_string(value, Color.MAGENTA)
				picker.custom_minimum_size = Vector2(120, 28)
				picker.color_changed.connect(func(c: Color) -> void:
					rec[field] = "#" + c.to_html(false)
					_mark_dirty())
				return picker
			if field == "description":
				var te := TextEdit.new()
				te.text = value
				te.custom_minimum_size.y = 64
				te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
				te.text_changed.connect(func() -> void:
					rec[field] = te.text
					_mark_dirty())
				return te
			var le := LineEdit.new()
			le.text = value
			le.text_changed.connect(func(t: String) -> void:
				rec[field] = t
				_mark_dirty()
				if field == "name":
					_refresh_list())
			return le
	var raw := LineEdit.new()
	raw.text = JSON.stringify(value)
	raw.tooltip_text = "Raw JSON value"
	raw.text_submitted.connect(func(t: String) -> void:
		var parsed: Variant = JSON.parse_string(t)
		if parsed != null:
			rec[field] = parsed
			_mark_dirty())
	return raw


func _choice(rec: Dictionary, field: String, options: Array, allow_unknown: bool) -> OptionButton:
	var ob := OptionButton.new()
	var current := str(rec[field])
	for o in options:
		ob.add_item(str(o))
	if allow_unknown and not current in options:
		ob.add_item(current + " (missing!)")
	for i in ob.item_count:
		if ob.get_item_text(i) == current or ob.get_item_text(i) == current + " (missing!)":
			ob.select(i)
	ob.item_selected.connect(func(i: int) -> void:
		rec[field] = ob.get_item_text(i).trim_suffix(" (missing!)")
		_mark_dirty())
	return ob


## Comma-separated ids plus an "add" dropdown.
func _id_list(rec: Dictionary, field: String, options: Array) -> Control:
	var box := HBoxContainer.new()
	var le := LineEdit.new()
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text = ", ".join(PackedStringArray(rec[field]))
	le.tooltip_text = "Comma-separated ids. Valid: " + ", ".join(PackedStringArray(options))
	le.text_changed.connect(func(t: String) -> void:
		var ids: Array = []
		for part in t.split(",", false):
			if part.strip_edges() != "":
				ids.append(part.strip_edges())
		rec[field] = ids
		_mark_dirty())
	box.add_child(le)
	var add := OptionButton.new()
	add.add_item("+ add")
	for o in options:
		add.add_item(str(o))
	add.item_selected.connect(func(i: int) -> void:
		if i > 0:
			var ids: Array = rec[field]
			ids.append(add.get_item_text(i))
			le.text = ", ".join(PackedStringArray(ids))
			_mark_dirty()
		add.select(0))
	box.add_child(add)
	return box


# --- records ---------------------------------------------------------------

func _new_id_or_warn() -> String:
	var id := _id_edit.text.strip_edges()
	if _table != "terrain":
		id = id.to_snake_case()
	if not GameData.is_valid_id(_table, id):
		_say("[color=orange]Bad id '%s'. Use lowercase_snake_case (terrain: one character).[/color]" % id)
		return ""
	if db.table(_table).has(id):
		_say("[color=orange]%s.%s already exists.[/color]" % [_table, id])
		return ""
	return id


func _add_record() -> void:
	var id := _new_id_or_warn()
	if id == "":
		return
	var rec := GameData.new_record(_table)
	if rec.has("name"):
		rec["name"] = id.capitalize()
	db.tables[_table][id] = rec
	_mark_dirty()
	_record_id = id
	_refresh_list()
	_build_form()


func _duplicate_record() -> void:
	if _record_id == "":
		return
	var id := _new_id_or_warn()
	if id == "":
		return
	db.tables[_table][id] = db.table(_table)[_record_id].duplicate(true)
	_mark_dirty()
	_record_id = id
	_refresh_list()
	_build_form()


func _rename_record() -> void:
	if _record_id == "":
		return
	var id := _new_id_or_warn()
	if id == "":
		return
	var old := _record_id
	var renamed := {}
	for k in db.table(_table):
		renamed[id if k == old else k] = db.table(_table)[k]
	db.tables[_table] = renamed
	var touched := 0
	for t in GameData.REFS:
		for field in GameData.REFS[t]:
			if GameData.REFS[t][field] != _table:
				continue
			for rid in db.table(t):
				var rec: Dictionary = db.table(t)[rid]
				if rec.get(field) is Array:
					var arr: Array = rec[field]
					for i in arr.size():
						if arr[i] == old:
							arr[i] = id
							touched += 1
							_dirty_tables[t] = true
				elif rec.get(field) == old:
					rec[field] = id
					touched += 1
					_dirty_tables[t] = true
	_mark_dirty()
	_record_id = id
	_refresh_list()
	_build_form()
	_say("Renamed %s → %s and updated %d reference(s). Maps are not updated: run Validate." % [old, id, touched])


func _delete_record() -> void:
	db.tables[_table].erase(_record_id)
	_mark_dirty()
	_say("Deleted %s.%s. Run Validate to find anything that still uses it." % [_table, _record_id])
	_select_table(_table)


func _save_all() -> void:
	var saved := PackedStringArray()
	for t in _dirty_tables:
		var err := db.save_table(t)
		if err != OK:
			_say("[color=red]Saving %s failed: %s[/color]" % [t, error_string(err)])
			return
		saved.append(t)
	_dirty_tables.clear()
	_save_button.text = "Save All"
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_say("Saved: %s" % (", ".join(saved) if saved.size() > 0 else "nothing changed"))
	_validate()
	data_saved.emit()


func _validate() -> void:
	var errors := db.validate()
	for p in GameData.list_maps():
		var m := BattleMap.load_file(p)
		if m != null:
			for e in m.validate(db):
				errors.append("%s: %s" % [p.get_file(), e])
	if errors.is_empty():
		_say("[color=green]All data and maps are consistent.[/color]")
	else:
		_say("[color=orange]%d problem(s):[/color]\n• %s" % [errors.size(), "\n• ".join(errors)])


func _say(text: String) -> void:
	_problems.clear()
	_problems.append_text(text)
