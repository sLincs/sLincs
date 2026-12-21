extends SceneTree
## Art preview only. No encounter, party, save or combat state is required.
## scripts/play.sh enemies [unit_id] or scripts/play.sh uniforms [job]

const Model := preload("res://src/battle/models/battle_model.gd")
const MODES := ["Idle", "Move", "Attack", "Knockout"]
const GEAR := ["Starting gear", "Base uniform", "Epic armor", "Legendary armor"]
const CENTER := Vector2i(4, 6)

var ids := Model.chapter_one_enemies()
var db := GameData.load_all()
var art := CharacterArt.load_manifest()
var meshes := {}
var model := Model.new()
var title := MenuStyle.label("", "CardName")
var number := MenuStyle.label("", "Heading")
var motion := Button.new()
var options := PanelContainer.new()
var team_button := Button.new()
var gender_button := Button.new()
var gear_button := Button.new()
var allied := false
var gender := ""
var gear := 0
var index := 0
var mode := 0
var elapsed := 0.0


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--uniforms":
		args.remove_at(0)
		ids = Model.uniform_ids()
		allied = true
		if not args.is_empty():
			args[0] = "enemy_" + args[0].trim_prefix("enemy_")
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
	camera.size = 2.72
	camera.rotation_degrees.x = -18
	stage.add_child(camera)
	stage.add_child(model)
	model.position = MapBuilder.cell_to_world(map, CENTER)
	model.rotation_degrees.y = -28
	camera.position = model.position + Vector3.UP*0.82 + camera.basis.z*12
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
	options.theme = plate.theme
	root.add_child(options)
	var choices := HBoxContainer.new()
	options.add_child(choices)
	team_button.custom_minimum_size.x = 164
	gender_button.custom_minimum_size.x = 164
	gear_button.custom_minimum_size.x = 274
	_button(choices, "", _team, team_button)
	_button(choices, "", _gender, gender_button)
	_button(choices, "", _gear.bind(1), gear_button)
	options.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	options.grow_horizontal = Control.GROW_DIRECTION_BOTH
	options.offset_top = 20


func _button(row: HBoxContainer, text: String, action: Callable, button := Button.new()) -> void:
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)


func _select(delta: int) -> void:
	index = posmod(index + delta, ids.size())
	var unit := BattleUnit.from_data(db, ids[index])
	options.visible = unit.gender != "none"
	var shared := unit.job in Model.JobOutfit.ALLIES
	team_button.visible = shared
	gear_button.visible = shared
	if shared:
		unit.team = "player" if allied else "enemy"
		team_button.text = "▲   " + ("Ally" if allied else "Enemy")
		gear_button.text = "Tab   ·   " + GEAR[gear]
		# A fitting on a temporary model, independent of the party's stash and levels.
		if gear == 1:
			unit.equipment.clear()
		elif gear >= 2:
			for item in unit.equipment:
				if db.get_record("items", item).slot == "armor":
					unit.equipment.remove_at(unit.equipment.find(item))
					break
			unit.equipment.append("dawnsworn_plate" if gear == 2 else "glory_armor")
	if options.visible:
		if gender != "":
			unit.gender = gender
		gender_button.text = "▼   " + unit.gender.capitalize()
	title.text = unit.display_name
	number.text = "CHAPTER I    •    %02d / %02d" % [index+1, ids.size()]
	model.dress(db, art, unit, meshes)
	_pose()


func _team() -> void:
	if team_button.is_visible_in_tree():
		allied = not allied
		_select(0)


func _gender() -> void:
	if options.visible:
		var current := gender if gender != "" else str(db.get_record("units", ids[index]).gender)
		gender = "female" if current == "male" else "male"
		_select(0)


func _gear(delta: int) -> void:
	if gear_button.is_visible_in_tree():
		gear = posmod(gear + delta, GEAR.size())
		_select(0)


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
	if Input.is_action_just_pressed("ui_up"):
		_team()
	if Input.is_action_just_pressed("ui_down"):
		_gender()
	if Input.is_action_just_pressed("tab_prev", true):
		_gear(-1)
	elif Input.is_action_just_pressed("tab_next"):
		_gear(1)
	if Input.is_action_just_pressed("ui_accept"):
		_cycle()
	if MODES[mode] == "Attack":
		elapsed = fmod(elapsed + delta, 1.2)
		model.strike = maxf(0.0, minf(elapsed / 0.08, (0.2 - elapsed) / 0.12))
	return Input.is_action_just_pressed("ui_cancel")
