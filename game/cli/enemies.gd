extends SceneTree
## Art preview only. No encounter, party, save or combat state is required.
## scripts/play.sh enemies [unit_id]

const Model := preload("res://src/battle/models/battle_model.gd")
const MODES := ["Idle", "Move", "Attack", "Knockout"]
const CENTER := Vector2i(4, 6)

var ids := Model.chapter_one_enemies()
var db := GameData.load_all()
var art := CharacterArt.load_manifest()
var meshes := {}
var model := Model.new()
var title := MenuStyle.label("", "CardName")
var number := MenuStyle.label("", "Heading")
var motion := Button.new()
var index := 0
var mode := 0
var elapsed := 0.0


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		index = ids.find(args[0])
		if index == -1:
			printerr("Expected one of ", ", ".join(ids))
			quit(1)
			return
	_stage()
	_controls()
	_select(0)


func _stage() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var map := BattleMap.from_dict({"width": 9, "depth": 10, "terrain": [
		"ttttttttt", "ttttgtttt", "ttggggttt", "ttfgdgftt", "gtfgdgftg",
		"gtggdggtg", "ggfgsgfgg", "ggggdgggg", "ggggdgggg", "ggggdgggg"]})
	map.set_height(CENTER, 1)
	MapBuilder.build(stage, map, db.table("terrain"))
	var sun := MapBuilder.add_lighting(stage)
	sun.rotation_degrees = Vector3(-52, 52, 0)
	sun.light_energy = 0.51
	sun.directional_shadow_max_distance = 18.0
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, -148, 0)
	rim.light_color = Color("#b1ceff")
	rim.light_energy = 0.26
	stage.add_child(rim)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.52
	camera.rotation_degrees.x = -18
	stage.add_child(camera)
	stage.add_child(model)
	model.position = MapBuilder.cell_to_world(map, CENTER)
	model.rotation_degrees.y = -28
	camera.position = model.position + Vector3.UP*0.73 + camera.basis.z*12
	root.msaa_3d = Viewport.MSAA_4X


func _controls() -> void:
	var plate := PanelContainer.new()
	plate.theme = MenuStyle.make_theme()
	root.add_child(plate)
	var strip := HBoxContainer.new()
	plate.add_child(strip)
	_button(strip, "Q   Previous", _select.bind(-1))
	var caption := VBoxContainer.new()
	caption.custom_minimum_size.x = 290
	strip.add_child(caption)
	for label: Label in [number, title]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_child(label)
	_button(strip, "Next   E", _select.bind(1))
	_button(strip, "◀   Turn", _turn.bind(-1))
	_button(strip, "Turn   ▶", _turn.bind(1))
	motion.custom_minimum_size.x = 206
	_button(strip, "", _cycle, motion)
	_button(strip, "Exit", quit)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_bottom = -24


func _button(row: HBoxContainer, text: String, action: Callable, button := Button.new()) -> void:
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)


func _select(delta: int) -> void:
	index = posmod(index + delta, ids.size())
	var unit := BattleUnit.from_data(db, ids[index])
	title.text = unit.display_name
	number.text = "CHAPTER I    •    %02d / %02d" % [index+1, ids.size()]
	model.dress(db, art, unit, meshes)
	_pose()


func _turn(direction: int) -> void:
	model.rotation.y += direction * PI/4


func _cycle() -> void:
	mode = (mode+1) % MODES.size()
	_pose()


func _pose() -> void:
	motion.text = "Enter   ·   " + MODES[mode]
	elapsed = 0.0
	model.walking = MODES[mode] == "Move"
	model.down = MODES[mode] == "Knockout"
	model.strike = 0.0
	model.pose(0.0)


func _process(delta: float) -> bool:
	if Input.is_action_just_pressed("menu_prev"):
		_select(-1)
	if Input.is_action_just_pressed("menu_next"):
		_select(1)
	if Input.is_action_just_pressed("ui_left"):
		_turn(-1)
	if Input.is_action_just_pressed("ui_right"):
		_turn(1)
	if Input.is_action_just_pressed("ui_accept"):
		_cycle()
	if MODES[mode] == "Attack":
		elapsed = fmod(elapsed + delta, 1.2)
		model.strike = maxf(0.0, minf(elapsed / 0.08, (0.2 - elapsed) / 0.12))
	return Input.is_action_just_pressed("ui_cancel")
