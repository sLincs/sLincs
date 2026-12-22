@tool
extends VBoxContainer
## Eight-way walk preview. Each direction shares the same four-frame beat.

const ROOT := "res://art/squires/"
const DIRECTIONS := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const LABELS := ["Front", "Front right", "Right", "Back right", "Back", "Back left", "Left", "Front left"]
const GOLD := Color("#ebc57d")
const IVORY := Color("#fff1d2")

var _party: Array
var _unit := 0
var _gear := 0
var _direction := 1
var _loops := 0
var _paused := false
var _sprite := AnimatedSprite2D.new()
var _stage := Control.new()
var _units: Array[Button] = []
var _angles: Array[Button] = []
var _turn := CheckButton.new()
var _pause: Button
var _gear_bar := HBoxContainer.new()
var _reported_playback := false
var _art: CharacterArt  # loaded the first time the tab shows


func _ready() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "party.json"))
	_party = manifest.characters
	_stage.name = "Turntable"
	var bar := HBoxContainer.new()
	add_child(bar)
	var people := ButtonGroup.new()
	for i in _party.size():
		var button := _button(bar, _party[i].name, _select.bind(i), people)
		button.custom_minimum_size.x = 80
		button.add_theme_constant_override("icon_max_width", 34)
		_units.append(button)
	_units[0].button_pressed = true
	bar = HBoxContainer.new()
	add_child(bar)
	bar.add_child(_gear_bar)
	bar.add_spacer(false)
	_pause = _button(bar, "Pause", _toggle_pause)
	_pause.custom_minimum_size.x = 72
	_button(bar, "Step", _step).tooltip_text = "Pause and advance one frame"
	_turn.text = "Auto-turn"
	_turn.button_pressed = true
	bar.add_child(_turn)

	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	_stage.custom_minimum_size.y = 220
	_stage.draw.connect(_draw_stage)
	_stage.resized.connect(_fit_sprite)
	add_child(_stage)
	_sprite.centered = false
	_sprite.offset = Vector2(-80, -220)
	_sprite.frame_changed.connect(_refresh_angles)
	_sprite.animation_looped.connect(_on_loop)
	_stage.add_child(_sprite)

	var strip := HBoxContainer.new()
	add_child(strip)
	var facing := ButtonGroup.new()
	for i in DIRECTIONS.size():
		var view := _button(strip, DIRECTIONS[i], _face.bind(i, true), facing)
		view.size_flags_horizontal = SIZE_EXPAND_FILL
		view.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		view.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		view.expand_icon = true
		view.tooltip_text = LABELS[i] + " · Lock direction"
		_angles.append(view)
	strip.custom_minimum_size.y = 136
	visibility_changed.connect(_sync_playback)
	_sync_playback()


func _button(parent: Control, title: String, action: Callable, group: ButtonGroup = null) -> Button:
	var button := Button.new()
	button.text = title
	button.toggle_mode = group != null
	button.button_group = group
	if group:
		# Editor themes tint selected icons. The preview should preserve the sprite palette.
		for state in ["pressed", "hover_pressed", "focus", "hover"]:
			button.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
		var selected := StyleBoxFlat.new()
		selected.bg_color = Color("#264850")
		selected.border_color = GOLD
		selected.set_border_width_all(2)
		selected.set_corner_radius_all(4)
		selected.set_content_margin_all(4.0)
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _sync_playback() -> void:
	if not is_visible_in_tree():
		_sprite.pause()
		return
	if _art == null:
		_art = CharacterArt.load_manifest(ROOT + "party.json")
		_equip(_gear)
	if _paused:
		_sprite.pause()
	else:
		_sprite.play()


func _select(index: int) -> void:
	_unit = index
	_fill_outfits()
	var file: String = _party[index].frames[_outfit()]
	_sprite.sprite_frames = load(ROOT + "frames/" + file)
	_face(_direction, false)
	if not _paused and is_visible_in_tree():
		_sprite.play()
	_fit_sprite()


func _equip(index: int) -> void:
	_gear = index
	for i in _units.size():
		var unit: Dictionary = _party[i]
		_units[i].icon = _art.face(unit.unit_id, mini(index, unit.outfits.size() - 1), "neutral", "portraits")
	_select(_unit)


## The shown character's outfit: the picked one, or its last when it has fewer.
func _outfit() -> int:
	return mini(_gear, _party[_unit].outfits.size() - 1)


## One button per outfit of the shown character, hidden when it has only one.
func _fill_outfits() -> void:
	for old in _gear_bar.get_children():
		_gear_bar.remove_child(old)
		old.queue_free()
	var unit: Dictionary = _party[_unit]
	var group := ButtonGroup.new()
	for i in unit.outfits.size():
		var title := str(unit.outfits[i]).trim_prefix(str(unit.unit_id) + "-").replace("-", " ").capitalize()
		_button(_gear_bar, title, _equip.bind(i), group).button_pressed = i == _outfit()
	_gear_bar.visible = unit.outfits.size() > 1


func _face(index: int, manual: bool) -> void:
	if manual:
		_turn.button_pressed = false
	_loops = 0
	_direction = index
	_angles[index].button_pressed = true
	var frame := _sprite.frame
	_sprite.animation = DIRECTIONS[index]
	_sprite.frame = frame
	_refresh_angles()
	_stage.queue_redraw()


func _refresh_angles() -> void:
	if _sprite.sprite_frames == null:
		return
	for i in _angles.size():
		_angles[i].icon = _sprite.sprite_frames.get_frame_texture(DIRECTIONS[i], _sprite.frame)


func _on_loop() -> void:
	if not _reported_playback and "--squires" in OS.get_cmdline_user_args() and is_visible_in_tree():
		print("Tactics / Squires — %s walk playing in the editor" % _party[_unit].name)
		_reported_playback = true
	if _turn.button_pressed:
		_loops += 1
		if _loops >= 3:
			_face((_direction + 1) % DIRECTIONS.size(), false)


func _toggle_pause() -> void:
	_paused = not _paused
	_pause.text = "Play" if _paused else "Pause"
	_sync_playback()


func _step() -> void:
	if not _paused:
		_toggle_pause()
	var count := _sprite.sprite_frames.get_frame_count(_sprite.animation)
	_sprite.frame = (_sprite.frame + 1) % count


func _fit_sprite() -> void:
	var area := _stage.size
	var zoom := minf(area.y / 265.0, area.x / 510.0)
	_sprite.scale = Vector2.ONE * zoom
	_sprite.position = Vector2(area.x * 0.5, area.y * 0.89).round()
	_stage.queue_redraw()


func _draw_stage() -> void:
	if _art == null:
		return
	var canvas := _stage
	var area := canvas.size
	var foot := _sprite.position
	var zoom := _sprite.scale.x
	var font := get_theme_default_font()
	canvas.draw_rect(Rect2(Vector2.ZERO, area), Color("#15353c"))
	canvas.draw_set_transform(foot, 0, Vector2(zoom, zoom * 0.29))
	canvas.draw_circle(Vector2.ZERO, 84, Color("#21474b"))
	canvas.draw_circle(Vector2.ZERO, 58, Color("#0f292e"))
	canvas.draw_circle(Vector2.ZERO, 92, Color("#699494"), false, 1.5, true)
	for i in DIRECTIONS.size():
		var pos := Vector2.DOWN.rotated(-i * TAU / 8.0) * 92
		canvas.draw_circle(pos, 6 if i == _direction else 3, GOLD if i == _direction else Color("#81a4a1"))
	canvas.draw_set_transform(Vector2.ZERO)
	var margin := 24.0
	var side := area.x * 0.5 - zoom * 94 - margin * 2
	var unit: Dictionary = _party[_unit]
	var caption := "%s   /   LV %d" % [unit.job.replace("_", " ").to_upper(), unit.level]
	if unit.hero:
		caption = "HERO   /   " + caption
	canvas.draw_string(font, Vector2(margin, 37), caption, HORIZONTAL_ALIGNMENT_LEFT, side, 14, GOLD)
	canvas.draw_string(font, Vector2(margin, 77), _party[_unit].name, HORIZONTAL_ALIGNMENT_LEFT, side, 34, IVORY)
	var right := area.x - side - margin
	canvas.draw_string(font, Vector2(right, 37), "FACING", HORIZONTAL_ALIGNMENT_RIGHT, side, 14, GOLD)
	canvas.draw_string(font, Vector2(right, 71), LABELS[_direction], HORIZONTAL_ALIGNMENT_RIGHT, side, 24, IVORY)
	var width := minf(94.0, side / 3.0)
	var base := area.y - margin
	var height := width * 1.125
	canvas.draw_string(font, Vector2(margin, base - height - 12), "DIALOGUE", HORIZONTAL_ALIGNMENT_LEFT, side, 14, GOLD)
	for mood in CharacterArt.FACE_MOODS.size():
		var face := _art.face(unit.unit_id, _outfit(), CharacterArt.FACE_MOODS[mood])
		if face != null:
			canvas.draw_texture_rect(face, Rect2(margin + mood * width, base - height, width, height), false)
	var fps := _sprite.sprite_frames.get_animation_speed(_sprite.animation)
	canvas.draw_string(font, Vector2(right, base), "Walk   ·   %d fps" % fps, HORIZONTAL_ALIGNMENT_RIGHT, side, 16, IVORY)
