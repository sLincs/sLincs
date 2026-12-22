class_name TitleScreen
extends Control
## The game's first screen (the main scene). New Game departs from Westhaven on the world map,
## Continue loads the most recent save, Load Game lists the five slots, Options edits the settings
## and Quit closes the game.

const SCENE := "res://scenes/title.tscn"
const WORLD := "res://scenes/world.tscn"

var db: GameData
var art: CharacterArt
var settings := GameSettings.new()
var continue_button: Button
var load_button: Button
var latest := {}  # SaveGame.latest()
var page: Control  # the open slot list or settings, in place of the main menu
var _header := TextureRect.new()  # the game's name, hidden while a page needs the room
var _frame := PanelContainer.new()
var _main := VBoxContainer.new()
var _note := MenuStyle.label("", "Hint")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	db = GameData.load_all()
	art = CharacterArt.load_manifest()
	if (settings.read() or settings.read(GameSettings.PATH + ".bak")) and DisplayServer.get_name() != "headless":
		settings.apply_display(get_window())
	MenuStyle.use_skin(settings.options.theme, get_window())
	theme = MenuStyle.make_theme()
	var chart := TextureRect.new()
	chart.texture = preload("res://art/world/continent.png")
	chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	chart.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(chart)
	chart.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var vignette := GradientTexture2D.new()
	vignette.fill = GradientTexture2D.FILL_RADIAL
	vignette.fill_from = Vector2(0.5, 0.45)
	vignette.fill_to = Vector2(1, 1)
	vignette.gradient = Gradient.new()
	vignette.gradient.colors = PackedColorArray([Color("060e2290"), Color("01091be6")])
	var shade := TextureRect.new()
	shade.texture = vignette
	shade.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.theme = PauseTheme.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	column.add_child(_header)
	_build_crest()
	_main.theme = _header.theme
	_frame.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(_frame)
	_frame.draw.connect(PauseTheme.draw_frame.bind(_frame))
	_frame.add_child(_main)
	_main.custom_minimum_size.x = 380
	PauseTheme.button(_main, "New Game", new_game, "Choice")
	continue_button = PauseTheme.button(_main, "Continue", continue_game, "Choice")
	load_button = PauseTheme.button(_main, "Load Game", _open_slots, "Choice")
	PauseTheme.button(_main, "Options", _open_options, "Choice")
	PauseTheme.button(_main, "Quit", get_tree().quit, "Choice")
	for b: Button in _main.find_children("*", "Button", false, false):
		b.custom_minimum_size.y = 54
		b.mouse_entered.connect(func() -> void:
			if b.focus_mode != FOCUS_NONE:
				b.grab_focus())
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main.add_child(_note)
	_refresh()


## Keep both lines live so the title uses the same face as the other screens.
func _build_crest() -> void:
	_header.theme = MenuStyle.label_shadow()
	_header.texture = preload("res://art/world/title_crest.png")
	_header.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_header.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_header.custom_minimum_size = Vector2(1080, 384)
	_header.size_flags_horizontal = SIZE_SHRINK_CENTER
	var title := PauseTheme.label(_header, "Lincs’ CrusadE", "Title", true)
	var face := FontVariation.new()
	face.base_font = GameFonts.title()
	face.spacing_glyph = 18
	face.variation_transform = Transform2D.IDENTITY.scaled(Vector2(1.5, 1))
	title.add_theme_font_override("font", face)
	title.add_theme_font_size_override("font_size", 72)
	title.position = Vector2(174, 164)
	title.size.x = 720
	var gold := ShaderMaterial.new()
	gold.shader = preload("res://src/world/title_gold.gdshader")
	title.material = gold
	var subtitle := PauseTheme.label(_header, "OF MAGIC AND VIGOR", "Caption", true)
	var small_caps := FontVariation.new()
	small_caps.base_font = _header.get_theme_font("font", "Heading")
	small_caps.spacing_glyph = 6
	subtitle.add_theme_font_override("font", small_caps)
	subtitle.add_theme_font_size_override("font_size", 21)
	subtitle.position = Vector2(180, 264)
	subtitle.size.x = 720
	_header.draw.connect(_draw_flourishes.bind(subtitle))


func _draw_flourishes(subtitle: Label) -> void:
	var half_width := subtitle.get_minimum_size().x * 0.5 + 18.0
	var center := Vector2(_header.size.x * 0.5, subtitle.position.y + subtitle.size.y * 0.5)
	for side in [-1, 1]:
		var tip := center + Vector2(side * half_width, 0)
		var end := center + Vector2(side * 300, 0)
		_header.draw_line(tip, end, PauseTheme.BRASS, 1.0, true)
		PauseTheme.diamond(_header, tip, 4)
		PauseTheme.diamond(_header, end, 2)


## Rechecks the save slots: Continue and Load Game need a save that loads.
func _refresh() -> void:
	latest = SaveGame.latest(db)
	var none := latest.is_empty()
	var choices: Array = []
	for b: Button in _main.find_children("*", "Button", false, false):
		if b == continue_button or b == load_button:
			b.disabled = none
			b.focus_mode = FOCUS_NONE if none else FOCUS_ALL
		if not b.disabled:
			choices.append(b)
	MenuStyle.chain(choices)
	if none:
		_note.text = "No saved journeys yet."
	else:
		var w: WorldTravel = latest.journey
		_note.text = "Latest: Slot %d   ·   %s   ·   %s" % [latest.slot, db.get_record("settlements", w.current).name, SaveGame.when(latest.saved_at)]
	(continue_button if not none else choices[0] as Button).grab_focus()


func new_game() -> void:
	_start(null)


func continue_game() -> void:
	if not latest.is_empty():
		_start(latest.journey)


## The world map with a loaded journey, or a new one from Westhaven when null.
func _start(journey: WorldTravel) -> void:
	var screen := load(WORLD).instantiate() as WorldScreen
	screen.journey = journey
	get_tree().change_scene_to_node(screen)


func _open_slots() -> void:
	var slots := SaveMenu.new(db, art)
	slots.loaded.connect(_start)
	slots.closed.connect(_close_page)
	_push(slots)


func _open_options() -> void:
	var menu := SettingsMenu.new(settings)
	menu.cancelled.connect(_close_page)
	menu.applied.connect(func(saved: GameSettings) -> void:
		var previous := settings
		settings = saved.copy()
		if DisplayServer.get_name() != "headless":
			settings.apply_display(get_window(), previous)
		MenuStyle.use_skin(settings.options.theme, get_window())
		_close_page())
	_push(menu)


func _push(next: Control) -> void:
	_main.hide()
	_header.hide()
	page = next
	_frame.add_child(next)


func _close_page() -> void:
	if page == null:
		return
	page.hide()
	page.queue_free()
	page = null
	_main.show()
	_header.show()
	_refresh()


func _input(event: InputEvent) -> void:
	if page is SettingsMenu and page.capturing(event):
		get_viewport().set_input_as_handled()
		return
	var right_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	if page != null and (right_click or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		if page is SaveMenu:
			page.back()
		else:
			_close_page()
