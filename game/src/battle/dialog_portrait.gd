extends TextureRect
## A bust assembled from the speaker's battle meshes. Only this viewport's
## transforms and material move, even when several units share the same outfit.

const ENAMEL := preload("res://src/battle/models/enamel.gdshader")
const BUST := ["Torso", "Mantle", "Insignia", "ArmL", "ArmR", "Crown", "Head"]
const SIZE := Vector2i(168, 132)
const BREAKS := " \t\n—"

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _bust := Node3D.new()
var _head: MeshInstance3D
var _enamel := ShaderMaterial.new()
var _line := ""
var _cursor := 0
var _word := 0
var _time := 0.0
var _mood := 0.0
var _target := Vector3.ZERO
var _gesture := Vector3.ZERO


func _init() -> void:
	custom_minimum_size = SIZE
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_filter = MOUSE_FILTER_IGNORE
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://src/battle/dialog_portrait.gdshader")
	material = shadow
	_view.size = SIZE * 2
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	texture = _view.get_texture()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_view.add_child(_bust)
	_enamel.shader = ENAMEL
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34, 24, 0)
	key.light_energy = 1.1
	_view.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-24, -116, 0)
	rim.light_color = Color("#c7e6ff")
	rim.light_energy = 0.72
	_view.add_child(rim)


func _ready() -> void:
	if _head == null:
		clear()


## Square, single-frame version used by character cards, pause and save slots.
func show_still(parts: Dictionary, mood: String) -> void:
	custom_minimum_size = Vector2.ZERO
	_view.size = Vector2i(264, 264)
	set_speaker(parts, mood, "")
	set_process(false)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func clear() -> void:
	hide()
	set_process(false)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for piece in _bust.get_children():
		piece.free()
	_head = null


func set_speaker(parts: Dictionary, mood: String, text: String) -> void:
	clear()
	if not parts.has("Head"):
		return
	var crown := 0.0
	for part: String in BUST:
		if not parts.has(part):
			continue
		var piece := MeshInstance3D.new()
		piece.name = part
		piece.mesh = parts[part].mesh
		piece.material_override = _enamel
		piece.position = parts[part].pivot - parts.Head.pivot
		_bust.add_child(piece)
		# The bombs and rock crab carry the top of their head on the shell.
		if part in ["Head", "Torso", "Crown"]:
			crown = maxf(crown, piece.position.y + piece.mesh.get_aabb().end.y)
		if part == "Head":
			_head = piece
	_camera.size = maxf(_head.mesh.get_aabb().size.x * 0.86, crown + 32.0)
	_camera.position = Vector3(0, crown - _camera.size * 0.43, 220)
	_mood = {"joy": 1.0, "worry": -1.0}.get(mood, 0.0)
	_enamel.set_shader_parameter("mood", _mood)
	_time = 0.0
	_line = text
	_cursor = 0
	_word = 0
	_target = Vector3.ZERO
	_gesture = Vector3.ZERO
	_pose()
	show()
	set_process(true)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


## Read the characters the text tween just crossed. Each word gets one beat,
## with rests at commas and a lift for questions and exclamations.
func read_to(ratio: float) -> void:
	var end := int(_line.length() * ratio)
	while _cursor < end:
		var c := _line[_cursor]
		if c in ".,;:…":
			_target = Vector3.ZERO
		elif c not in BREAKS and (_cursor == 0 or _line[_cursor - 1] in BREAKS):
			_word += 1
			var nod := 8.0 if _word % 2 else -5.0
			# Anticipate the last word, so even a short "Wait!" has an accent.
			var last := _cursor
			while last + 1 < _line.length() and _line[last + 1] not in BREAKS:
				last += 1
			if _line[last] in "?!":
				nod = -10.0
			var tilt := 7.0 if _line[last] == "?" else cos(_word * 1.2) * 4.0
			_target = Vector3(nod, sin(_word * 1.7) * 9.0, tilt)
		_cursor += 1


func finish_line() -> void:
	_target = Vector3.ZERO


func _process(delta: float) -> void:
	# Text reveal ignores battle speed. Scene pause still freezes both.
	var dt := delta / Engine.time_scale
	_time += dt
	_gesture = _gesture.lerp(_target, 1.0 - exp(-dt * 13.0))
	_pose()


func _pose() -> void:
	var breath := sin(_time * 2.5)
	_bust.rotation_degrees.y = 14.0 + _gesture.y * 0.22
	_bust.position.y = 0.65 * breath
	_head.rotation_degrees = Vector3(1.5 * breath - _mood * 6.0, 4.0, _mood * 6.0) + _gesture
	var blink := 1.0 - smoothstep(0.025, 0.115, absf(fmod(_time + 1.8, 3.1) - 3.0))
	if _mood > 0:
		blink = maxf(blink, 1.0 - smoothstep(0.18, 0.3, _time))
	_enamel.set_shader_parameter("blink", blink)
	_enamel.set_shader_parameter("brow_lift", -_gesture.x * 0.23)
