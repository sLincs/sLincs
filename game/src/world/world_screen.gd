class_name WorldScreen
extends Control
## Campaign map, reached from the title screen (New Game, Continue, Load Game) or directly with
## scripts/play.sh world. The battle scene passes the same journey back, including any unfinished
## walk. Selecting the town the party stands in offers Enter town: the TownMenu saves (large towns
## only), loads, opens the party or returns to the title screen.

var journey: WorldTravel
var reveal_from := -1
var chart := WorldChart.new()
var _art := CharacterArt.load_manifest()
var _settings := GameSettings.new()
var _chapter := MenuStyle.heading("")
var _kingdom := MenuStyle.label("", "CardName")
var _face := MenuStyle.Face.new(74)
var _level := MenuStyle.heading("")
var _here := MenuStyle.label("", "CardName")
var _title := MenuStyle.label("", "CardName", MenuStyle.GOLD)
var _detail := MenuStyle.label("")
var _action := Button.new()
var _party := Button.new()
var _menu: PartyScreen
var _town: TownMenu
var _busy := false
var _atlas := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	if journey == null:
		var world_seed := 1
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--seed="):
				world_seed = maxi(0, int(arg.trim_prefix("--seed=")))
		journey = WorldTravel.new(GameData.load_all(), world_seed)
	_atlas = OS.is_debug_build() and "--atlas" in OS.get_cmdline_user_args()
	if _atlas:
		journey.completed = journey.db.table("world_story").size()
	if (_settings.read() or _settings.read(GameSettings.PATH + ".bak")) and DisplayServer.get_name() != "headless":
		_settings.apply_display(get_window())
	MenuStyle.use_skin(_settings.options.theme, get_window())
	theme = MenuStyle.make_theme()
	var background := TextureRect.new()
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(chart)
	chart.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	chart.setup(journey, background)
	_build()
	_dress()
	if reveal_from >= 0 and reveal_from < journey.completed:
		_reveal(reveal_from, chart.camera(), chart.visibility_mask())
	elif not journey.steps.is_empty():
		_walk()
	else:
		_suggest()


func _build() -> void:
	var title := _panel(PRESET_TOP_LEFT, Vector2(24, 20))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	title.add_child(column)
	_chapter.theme = MenuStyle.label_shadow()
	column.add_child(_chapter)
	column.add_child(_kingdom)

	var legend := _panel(PRESET_TOP_RIGHT, Vector2(-24, 20))
	var key := HBoxContainer.new()
	legend.add_child(key)
	for name_tag: String in ["Capital", "Town", "Battle spot", "Story"]:
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(38, 38)
		key.add_child(icon)
		icon.draw.connect(_symbol.bind(icon, name_tag))
		key.add_child(MenuStyle.label(name_tag))

	var footer := _panel(PRESET_BOTTOM_WIDE, Vector2(24, -20))
	footer.offset_right = -24
	footer.custom_minimum_size.y = 126
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	footer.add_child(row)
	row.add_child(_face)
	var portrait := VBoxContainer.new()
	portrait.custom_minimum_size.x = 200
	portrait.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(portrait)
	portrait.add_child(_level)
	portrait.add_child(_here)
	row.add_child(VSeparator.new())
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(_title)
	_detail.add_theme_font_size_override("font_size", 18)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_detail)
	for button in [_party, _action]:
		button.theme_type_variation = "MenuTab"
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(165 if button == _party else 220, 56)
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(button)
	_party.pressed.connect(_open_party)
	_action.pressed.connect(_confirm)
	_action.add_theme_stylebox_override("normal", theme.get_stylebox("pressed", "MenuTab"))
	_action.add_theme_color_override("font_color", MenuStyle.INK)


func _panel(preset: LayoutPreset, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.add_theme_stylebox_override("panel", MenuStyle.Leather.new(MenuStyle.LEATHER, 16, 9))
	panel.set_anchors_and_offsets_preset(preset)
	if preset == PRESET_TOP_RIGHT:
		panel.grow_horizontal = GROW_DIRECTION_BEGIN
	if preset == PRESET_BOTTOM_WIDE:
		panel.grow_vertical = GROW_DIRECTION_BEGIN
	panel.position += offset
	return panel


func _symbol(icon: Control, kind: String) -> void:
	var at := icon.size * 0.5
	if kind == "Story":
		WorldChart.pennant(icon, at + Vector2(-11, 18))
	else:
		WorldChart.marker(icon, at, 15 if kind == "Capital" else 10, WorldChart.GREEN if kind == "Battle spot" else WorldChart.BLUE, kind == "Capital")


func _dress() -> void:
	var lincs := journey.party.member("lincs")
	var look := _art.dressed(journey.db, "lincs", lincs.job, lincs.equipment())
	_face.show_face(_art.dressed_face(look, "neutral", "portraits"), "Lincs")
	chart.hero.sprite_frames = look.frames
	chart.face(Vector2.ZERO)
	_level.text = "LINCS   ·   LV %d" % lincs.level


func _name_of(id: String) -> String:
	return journey.db.get_record("settlements", id).name


func _suggest() -> void:
	var goal: String = journey.next_event().get("place", journey.current)
	_select(goal)


func _select(id: String) -> void:
	chart.selected = id
	chart.preview = journey.steps if _busy else journey.route_to(id)
	chart.queue_redraw()
	_refresh()


func _refresh() -> void:
	var target := chart.selected
	var here := journey.db.get_record("settlements", journey.current)
	var count := journey.kingdoms().size()
	_kingdom.text = journey.db.get_record("kingdoms", here.kingdom).name
	_chapter.text = "WORLD MAP    /    " + ("ATLAS" if _atlas else "CHAPTER " + ["I", "II", "III", "IV"][count - 1])
	_here.text = here.name
	var pad := not Input.get_connected_joypads().is_empty()
	_party.text = "Party   [RT]" if pad else "Party   [Tab]"
	_party.disabled = _busy or journey.completed == 0
	_party.tooltip_text = "Available after Opening Ambush" if journey.completed == 0 else ""
	var confirm := "   [A]" if pad else "   [Enter]"
	_action.disabled = _busy
	var event := journey.next_event()
	if _busy:
		if not journey.steps.is_empty():
			_title.text = "Traveling to " + _name_of(journey.steps.back().place)
			_detail.text = journey.db.get_record("roads", journey.steps[0].road).name
			_action.text = "On the road"
		else:
			_title.text = "New roads"
			_detail.text = "Tracing the next route…"
			_action.text = "Charting…"
	elif target == journey.current and journey.story_here():
		_title.text = event.name
		_detail.text = event.text
		_action.text = ("Depart" if journey.completed == 0 else "Continue") + confirm
	elif target == journey.current:
		_title.text = here.name + ("   ·   Large town" if here.major else "")
		var cycle := "LB / RB" if pad else "Q / E"
		if here.major:
			_detail.text = "Enter the town to save your journey, or choose a destination (%s cycles)." % cycle
		else:
			_detail.text = "Enter the town for its options, or choose a destination (%s cycles). Saving needs a large town." % cycle
		_action.text = "Enter town" + confirm
	elif chart.preview.is_empty():
		_title.text = _name_of(target) + "   ·   Road closed"
		_detail.text = "Continue the story at %s." % _name_of(event.place) if not event.is_empty() else "No open road."
		_action.text = "Locked"
		_action.disabled = true
	else:
		var via := PackedStringArray()
		var chances: Array[int] = []
		for step in chart.preview:
			if step.chance > 0:
				chances.append(step.chance)
			if step.place != "" and step.place != target:
				via.append(_name_of(step.place))
		_title.text = "Travel to " + _name_of(target)
		var route: String = "Via %s" % ", ".join(via) if not via.is_empty() else journey.db.get_record("roads", chart.preview[0].road).name
		var odds := "%d%%" % chances.min() if chances.min() == chances.max() else "%d–%d%%" % [chances.min(), chances.max()]
		if chances.size() > 1:
			odds += " each"
		_detail.text = "%s   ·   %d battle spot%s   ·   %s" % [route, chances.size(), "" if chances.size() == 1 else "s", odds]
		_action.text = "Travel" + confirm


func _confirm() -> void:
	if _busy or _menu != null or _town != null or _action.disabled:
		return
	if chart.selected == journey.current and journey.story_here():
		if journey.completed == 0:
			_battle()
			return
		var prior := journey.completed
		var camera := chart.camera()
		var known := chart.visibility_mask()
		if journey.complete_scene():
			_reveal(prior, camera, known)
	elif chart.selected == journey.current:
		open_town()
	elif journey.depart(chart.selected):
		_walk()


func open_town() -> TownMenu:
	_town = TownMenu.new(journey, _art)
	_town.closed.connect(_close_town)
	_town.party_requested.connect(_open_party)
	_town.loaded.connect(_resume)
	_town.title_requested.connect(func() -> void: get_tree().change_scene_to_file(TitleScreen.SCENE))
	_town.quit_requested.connect(func() -> void: get_tree().quit())
	add_child(_town)
	return _town


func _close_town() -> void:
	_town.hide()  # it is still handling the input that closed it
	_town.queue_free()
	_town = null
	_refresh()


## Replaces this journey with a loaded save, on a fresh map.
func _resume(loaded: WorldTravel) -> void:
	var screen := load("res://scenes/world.tscn").instantiate() as WorldScreen
	screen.journey = loaded
	get_tree().change_scene_to_node(screen)


func _reveal(prior: int, camera: Rect2, known: Vector4) -> void:
	_busy = true
	chart.reveal = 0.0
	for id in journey.roads():
		var gate: String = journey.db.get_record("roads", id).after
		if journey.db.get_record("world_story", gate).order > prior:
			chart.revealing.append(id)
	_select(journey.current)
	var target := chart.camera()
	var visible_mask := chart.visibility_mask()
	if known != visible_mask:
		var zoom := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		zoom.tween_method(func(t: float) -> void:
			var frame := Rect2(camera.position.lerp(target.position, t), camera.size.lerp(target.size, t))
			chart.set_view(frame, known.lerp(visible_mask, t)), 0.0, 1.0, 1.1)
		await zoom.finished
	var trace := create_tween()
	trace.tween_method(func(t: float) -> void:
		chart.reveal = t
		chart.queue_redraw(), 0.0, 1.0, 1.2)
	await trace.finished
	chart.revealing.clear()
	_busy = false
	_suggest()


func _walk() -> void:
	_busy = true
	_select(journey.steps.back().place)
	while not journey.steps.is_empty():
		var destination: Vector2 = journey.steps[0].at
		chart.face(destination - journey.position)
		var seconds := journey.position.distance_to(destination) / 150.0
		var walk := create_tween()
		walk.tween_method(chart.move_to, journey.position, destination, seconds)
		await walk.finished
		journey.reach_vertex(journey.rng)
		if not journey.encounter.is_empty():
			chart.face(Vector2.ZERO)
			_title.text = "Battle!"
			_detail.text = journey.encounter.name
			await get_tree().create_timer(0.7).timeout
			_battle()
			return
		_refresh()
	_busy = false
	chart.face(Vector2.ZERO)
	_select(journey.current)


func _battle() -> void:
	var battle: Node = load("res://scenes/battle.tscn").instantiate()
	battle.journey = journey
	get_tree().change_scene_to_node(battle)


func _open_party() -> void:
	if _menu != null or _party.disabled:
		return
	_menu = PartyScreen.new().setup(journey.db, _art, journey.party)
	_menu.settings = _settings
	_menu.closed.connect(func() -> void:
		_settings = _menu.settings
		_menu.queue_free()
		_menu = null
		_dress()
		_refresh()
		if _town != null:
			_town.show()
			_town.focus_party())
	if _town != null:
		_town.hide()  # the party menu opens over the town and returns to it
	add_child(_menu)


func _unhandled_input(event: InputEvent) -> void:
	if _busy or _menu != null or _town != null:
		return
	if event.is_action_pressed("ui_accept"):
		_confirm()
	elif event.is_action_pressed("ui_cancel"):
		_select(journey.current)
	elif event.is_action_pressed("tab_next"):
		_open_party()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_select(journey.current)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var choice := chart.hit(event.position)
			if choice != "":
				_select(choice)
	else:
		for action: String in GameSettings.DIRECTIONS:
			if GameSettings.step_pressed(event, action):
				_neighbor(GameSettings.DIRECTIONS[action])
				return
		for action in ["menu_prev", "menu_next"]:
			if event.is_action_pressed(action):
				var ids := journey.settlements()
				var index := ids.find(chart.selected) + (1 if action == "menu_next" else -1)
				_select(ids[posmod(index, ids.size())])


func _neighbor(direction: Vector2) -> void:
	var best := INF
	var pick := chart.selected
	for id in journey.settlements():
		var delta := journey.point(id) - journey.point(chart.selected)
		var ahead := delta.dot(direction)
		if ahead <= 0.0:
			continue
		var cost := delta.length_squared() / ahead
		if cost < best:
			best = cost
			pick = id
	_select(pick)
