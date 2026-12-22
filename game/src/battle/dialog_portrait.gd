extends TextureRect
## A bust assembled from the speaker's battle meshes that acts out the line's mood (DialogEmotes):
## its face, pose and looping motion, an accent on each spoken word, blinks and breathing.
## Only this viewport's transforms and material move, even when several units share an outfit.

const ENAMEL := preload("res://src/battle/models/enamel.gdshader")
const Emotes := preload("res://src/battle/dialog_emotes.gd")
const BUST := ["Torso", "Mantle", "Insignia", "ArmL", "ArmR", "Crown", "Head"]
const SIZE := Vector2i(168, 132)
const BREAKS := " \t\n—"
const NECK := Vector3(0, -8.5, -1.5)  # the head nods and turns about the top of the neck
const CHEST := Vector3(0, -30, 0)  # and the body leans about the chest
const TURN := 14.0  # the bust half faces the listener
const SHRUGS := {"ArmL": 1.0, "ArmR": 1.0, "Mantle": 0.6}  # how far each piece rises with a shrug

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _bust := Node3D.new()
var _head: MeshInstance3D
var _rest := {}  # each bust piece's resting position
var _enamel := ShaderMaterial.new()
var _mood := "neutral"
var _line := ""
var _cursor := 0
var _word := 0
var _time := 0.0
var _speaking := false
var _energy := 1.0
var _target := Vector3.ZERO
var _gesture := Vector3.ZERO
var _state := {}
var _from := {}  # the pose a new line from the same speaker eases out of
var _last_face: Mesh
var _next_blink := 0.0
var _blinks := 0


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
	_rest.clear()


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
		_rest[part] = piece.position
		_bust.add_child(piece)
		# The bombs and rock crab carry the top of their head on the shell.
		if part in ["Head", "Torso", "Crown"]:
			crown = maxf(crown, piece.position.y + piece.mesh.get_aabb().end.y)
		if part == "Head":
			_head = piece
	_camera.size = maxf(_head.mesh.get_aabb().size.x * 0.86, crown + 34.0)
	_camera.position = Vector3(0, crown - _camera.size * 0.42, 220)
	# A second line from the same speaker eases out of the last one's pose.
	_from = _state if _head.mesh == _last_face else {}
	_last_face = _head.mesh
	_mood = mood if Emotes.EMOTES.has(mood) else "neutral"
	_time = 0.0
	_line = text
	_cursor = 0
	_word = 0
	_speaking = not text.is_empty()
	_energy = 1.0
	_target = Vector3.ZERO
	_gesture = Vector3.ZERO
	_blinks = 0
	_next_blink = _blink_gap()
	_pose()
	show()
	set_process(true)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


## Read the characters the text tween just crossed. Each word gets one beat in the mood's style,
## with rests at commas and a lift for questions and exclamations.
func read_to(ratio: float) -> void:
	var end := int(_line.length() * ratio)
	while _cursor < end:
		var c := _line[_cursor]
		if c in ".,;:…":
			_target = Vector3.ZERO
		elif c not in BREAKS and (_cursor == 0 or _line[_cursor - 1] in BREAKS):
			_word += 1
			# Anticipate the last word, so even a short "Wait!" has an accent.
			var last := _cursor
			while last + 1 < _line.length() and _line[last + 1] not in BREAKS:
				last += 1
			_target = Emotes.beat(_mood, _word, _line[last])
		_cursor += 1


## The line is out: the speaker keeps acting, a little calmer, while the player reads.
func finish_line() -> void:
	_target = Vector3.ZERO
	_speaking = false


func _process(delta: float) -> void:
	# Text reveal ignores battle speed. Scene pause still freezes both.
	var dt := delta / Engine.time_scale
	_time += dt
	_energy = move_toward(_energy, 1.0 if _speaking else 0.6, dt * 0.5)
	_gesture = _gesture.lerp(_target, 1.0 - exp(-dt * 13.0))
	_pose()


func _pose() -> void:
	var state := Emotes.sample(_mood, _time, _energy)
	if not _from.is_empty():
		state = Emotes.blend(_from, state, smoothstep(0.0, 0.3, _time))
	_state = state
	var air := Emotes.breath(_mood)
	var breath := sin(_time * 2.5 * air.y) * air.x
	var head: Vector3 = state.head + _gesture + Vector3(1.5 * breath, 4.0, 0.0)
	var body: Vector3 = state.body + Vector3(0.0, TURN + 0.2 * head.y, 0.0)
	var lean := Basis.from_euler(body * (PI / 180.0))
	_bust.transform = Transform3D(lean, CHEST - lean * CHEST + Vector3(0.0, state.rise + 0.65 * breath, 0.0))
	var turn := Basis.from_euler(head * (PI / 180.0))
	_head.transform = Transform3D(turn, NECK - turn * NECK)
	if _rest.has("Crown"):
		_bust.get_node("Crown").transform = Transform3D(turn, NECK + turn * (_rest.Crown - NECK))
	var shrug: float = state.shrug + 0.25 * breath
	for part: String in SHRUGS:
		if _rest.has(part):
			_bust.get_node(part).position = _rest[part] + Vector3(0.0, shrug * SHRUGS[part], 0.0)
	for key in Emotes.FACE:
		_enamel.set_shader_parameter(key, state[key])
	_enamel.set_shader_parameter("brow_lift", state.brow_lift - 0.04 * _gesture.x)
	_enamel.set_shader_parameter("gaze", state.gaze)
	_enamel.set_shader_parameter("blink", _blink())


## Blinks come at uneven gaps, now and then two together, at the mood's rate and length.
func _blink() -> float:
	var rate := Emotes.blink(_mood)
	if rate.x <= 0.0:
		return 0.0
	var length := 0.17 * rate.y
	if _time > _next_blink + length:
		_blinks += 1
		_next_blink = _time + _blink_gap()
	var t := _time - _next_blink
	return smoothstep(0.0, length * 0.35, t) * (1.0 - smoothstep(length * 0.45, length, t))


func _blink_gap() -> float:
	var rate := maxf(Emotes.blink(_mood).x, 0.01)
	var luck := fposmod(sin(float(_blinks) * 12.9898 + 1.7) * 43758.5453, 1.0)
	if luck < 0.12 and _blinks > 0:
		return 0.22
	return 3.1 / rate * (0.55 + 0.9 * luck)
