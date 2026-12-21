extends TestCase
## Save slots: the journey's save data, safe writes, recovery and the menus that use them.

const SCRATCH := "user://test_saves"


## Points SaveGame at an empty scratch folder. Call _done() at the end of the test.
func _scratch() -> GameData:
	SaveGame.folder = SCRATCH
	DirAccess.make_dir_recursive_absolute(SCRATCH)
	for file in DirAccess.get_files_at(SCRATCH):
		DirAccess.remove_absolute(SCRATCH.path_join(file))
	return GameData.load_all()


func _done() -> void:
	for file in DirAccess.get_files_at(SCRATCH):
		DirAccess.remove_absolute(SCRATCH.path_join(file))
	SaveGame.folder = "user://saves"


## A journey standing in a large town (Highmere) after the king's seal, with some progress.
func _at_highmere(db: GameData) -> WorldTravel:
	var w := WorldTravel.new(db, 7)
	w.completed = 3
	w.current = "highmere"
	w.position = w.point("highmere")
	w.road_wins = 4
	w.party.gp = 1250
	w.party.add_item("healing_potion", 3)
	w.party.member("lincs").level = 6
	w.rng.randi()
	return w


func _write_raw(slot: int, data: Variant) -> void:
	var file := FileAccess.open(SaveGame.path(slot), FileAccess.WRITE)
	file.store_string(data if data is String else JSON.stringify(data))
	file.close()


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## A key press and release, as the keyboard sends them.
func _key(code: int) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		_root().push_input(key)


func _focused() -> String:
	var button := _root().gui_get_focus_owner() as Button
	return button.text if button != null else ""


func test_save_round_trip_keeps_story_party_place_and_journey_rolls() -> void:
	var db := _scratch()
	var w := _at_highmere(db)
	w.rng.state = -6917529027641081853  # beyond what a JSON double holds exactly
	w.playtime = 3725
	check_eq(SaveGame.write(db, 2, w), OK)
	var info := SaveGame.read(db, 2)
	check_eq(info.status, "ok")
	check(not info.backup)
	var back: WorldTravel = info.journey
	var expected := w.to_dict()
	var actual := back.to_dict()
	check(absi(int(actual.playtime) - 3725) <= 1, "play time")
	expected.erase("playtime")
	actual.erase("playtime")
	check_eq(actual, expected)
	check_eq(back.rng.state, w.rng.state, "64-bit state survives JSON")
	check_eq(back.rng.randi(), w.rng.randi(), "the next encounter roll matches")
	check_eq(back.position, back.point("highmere"))
	check(back.steps.is_empty() and back.encounter.is_empty())
	check_eq(back.party.owned("healing_potion"), w.party.owned("healing_potion"))
	check_eq(SaveGame.clock(3725), "1:02")
	check_eq(SaveGame.read(db, 1).status, "empty")
	_done()


func test_only_large_towns_between_trips_can_save() -> void:
	var db := _scratch()
	var w := WorldTravel.new(db)
	check_eq(w.save_problem(), "You can only save in a large town.", "Westhaven is a small town")
	w.completed = 2
	check(w.depart("highmere"))
	check_eq(w.save_problem(), "You can't save while traveling.")
	while not w.steps.is_empty():
		w.reach_vertex(w.rng)
		if not w.encounter.is_empty():
			check_eq(w.save_problem(), "You can't save while traveling.", "a pending battle")
			var b := w.make_battle()
			w.accept_result(b, b.end_battle("victory"))
	check_eq(w.current, "highmere")
	check_eq(w.save_problem(), "")
	for id: String in db.table("settlements"):
		w.current = id
		check_eq(w.save_problem() == "", db.get_record("settlements", id).major, id)
	w.current = "barleyford"
	check_eq(SaveGame.write(db, 1, w), ERR_UNAVAILABLE)
	check(not FileAccess.file_exists(SaveGame.path(1)), "nothing written in a small town")
	w.current = "highmere"
	check_eq(SaveGame.write(db, 0, w), ERR_UNAVAILABLE)
	check_eq(SaveGame.write(db, SaveGame.SLOTS + 1, w), ERR_UNAVAILABLE)
	_done()


func test_damaged_slot_falls_back_to_the_last_good_save() -> void:
	var db := _scratch()
	var w := _at_highmere(db)
	check_eq(SaveGame.write(db, 3, w), OK)
	w.party.gp = 4000
	check_eq(SaveGame.write(db, 3, w), OK)
	check(FileAccess.file_exists(SaveGame.path(3) + ".bak"), "the older save stays as a backup")
	check_eq(SaveGame.read(db, 3).journey.party.gp, 4000)
	_write_raw(3, "{\"version\": 1, \"saved_at\": 17")  # a crash mid-write
	var info := SaveGame.read(db, 3)
	check_eq(info.status, "ok")
	check(info.backup)
	check_eq(info.journey.party.gp, 1250)
	w.party.gp = 9
	check_eq(SaveGame.write(db, 3, w), OK)
	check_eq(SaveGame.read(db, 3).journey.party.gp, 9)
	check_eq(SaveGame.read(db, 3).backup, false)
	DirAccess.remove_absolute(SaveGame.path(3) + ".bak")
	_write_raw(3, "not json")
	check_eq(SaveGame.read(db, 3).status, "damaged")
	DirAccess.remove_absolute(SaveGame.path(3))
	_write_raw(3, "")
	DirAccess.rename_absolute(SaveGame.path(3), SaveGame.path(3) + ".bak")
	check_eq(SaveGame.read(db, 3).status, "damaged", "only a broken backup")
	_done()


func test_saves_with_bad_fields_or_from_a_newer_game_are_refused() -> void:
	var db := _scratch()
	var good := {"version": 1, "saved_at": 1797000000, "journey": _at_highmere(db).to_dict()}
	check(SaveGame.validate(db, good).is_empty(), "\n".join(SaveGame.validate(db, good)))
	var cases := {
		"newer than this game": func(d: Dictionary) -> void: d.version = SaveGame.VERSION + 1,
		"journey.version": func(d: Dictionary) -> void: d.journey.version = WorldTravel.VERSION + 1,
		"saved_at": func(d: Dictionary) -> void: d.saved_at = "yesterday",
		"journey.completed": func(d: Dictionary) -> void: d.journey.completed = 99,
		"unknown settlement": func(d: Dictionary) -> void: d.journey.current = "atlantis",
		"isn't visible yet": func(d: Dictionary) -> void: d.journey.current = "snowmelt",
		"journey.state": func(d: Dictionary) -> void: d.journey.state = 12.5,
		"journey.road_wins": func(d: Dictionary) -> void: d.journey.road_wins = -1,
		"journey.party": func(d: Dictionary) -> void: d.journey.party.inventory = {"no_such_item": 1},
		"starts at westhaven": func(d: Dictionary) -> void: d.journey.completed = 0,
	}
	for problem: String in cases:
		var broken: Dictionary = good.duplicate(true)
		cases[problem].call(broken)
		var errors := "\n".join(SaveGame.validate(db, broken))
		check(problem in errors, "%s: %s" % [problem, errors])
		_write_raw(1, broken)
		check_eq(SaveGame.read(db, 1).status, "damaged", problem)
	check(not SaveGame.validate(db, []).is_empty())
	check(not SaveGame.validate(db, {"version": 1, "saved_at": 1}).is_empty())
	_done()


func test_latest_save_is_the_newest_readable_slot() -> void:
	var db := _scratch()
	check(SaveGame.latest(db).is_empty())
	var data := {"version": 1, "saved_at": 1797000000, "journey": _at_highmere(db).to_dict()}
	_write_raw(4, data)
	data.saved_at = 1797000500
	data.journey.party.gp = 77
	_write_raw(2, data)
	_write_raw(5, "{\"broken\": true, \"saved_at\": 1897000000}")
	var latest := SaveGame.latest(db)
	check_eq(latest.slot, 2)
	check_eq(latest.journey.party.gp, 77)
	check_eq(SaveGame.slots(db).map(func(i: Dictionary) -> String: return i.status), ["empty", "ok", "empty", "ok", "damaged"])
	_done()


func test_town_menu_greys_out_save_in_small_towns_and_saves_in_large_ones() -> void:
	var db := _scratch()
	var art := CharacterArt.load_manifest()
	var w := WorldTravel.new(db)
	w.completed = 2
	w.current = "barleyford"
	var town := TownMenu.new(w, art)
	_root().add_child(town)
	check(town.save_button.disabled and town.reason.visible)
	check("large town" in town.reason.text)
	check(not town.load_button.disabled and not town.party_button.disabled)
	check(_root().gui_get_focus_owner() != town.save_button, "focus skips the greyed-out Save")
	town.save_button.pressed.emit()
	check_eq(town.slots, null, "a greyed-out Save does nothing")
	town.free()

	w = _at_highmere(db)
	town = TownMenu.new(w, art)
	_root().add_child(town)
	check(not town.save_button.disabled and not town.reason.visible)
	check_eq(_root().gui_get_focus_owner(), town.save_button)
	town.save_button.pressed.emit()
	var slots := town.slots
	check(slots != null and slots.journey == w)
	check_eq(slots.rows.size(), SaveGame.SLOTS)
	slots.rows[0].pressed.emit()
	check_eq(SaveGame.read(db, 1).status, "ok", "an empty slot saves at once")
	check("saved to Slot 1" in slots.status.text, slots.status.text)
	slots.rows[0].pressed.emit()
	check_eq(_root().gui_get_focus_owner().text, "Cancel", "overwriting asks first")
	var cancel := _root().gui_get_focus_owner() as Button
	cancel.pressed.emit()
	check_eq(_root().gui_get_focus_owner(), slots.rows[0])
	town.back()
	check_eq(town.slots, null)
	check_eq(_root().gui_get_focus_owner(), town.save_button)
	var picked: Array[WorldTravel] = []
	town.loaded.connect(func(j: WorldTravel) -> void: picked.append(j))
	town.load_button.pressed.emit()
	town.slots.rows[0].pressed.emit()
	check(picked.is_empty(), "loading over a journey asks first")
	(_root().gui_get_focus_owner().get_parent().get_child(1) as Button).pressed.emit()
	check_eq(picked.size(), 1)
	check_eq(picked[0].current, "highmere")
	check(town.slots.rows[1].disabled, "empty slots can't be loaded")
	town.free()
	_done()


func test_space_opens_the_town_menu_where_quit_offers_the_title_screen_or_the_desktop() -> void:
	var db := _scratch()
	var screen := WorldScreen.new()
	screen.journey = _at_highmere(db)
	_root().add_child(screen)
	screen._select("highmere")
	_key(KEY_SPACE)
	check(screen._town != null, "Space on the party's town opens the town menu")
	var options := screen._town._main.find_children("*", "Button", false, false).map(func(b: Button) -> String: return b.text)
	check_eq(options, ["Save game", "Load game", "Party", "Quit", "Leave town"])
	_key(KEY_UP)
	_key(KEY_UP)
	check_eq(_focused(), "Quit")
	_key(KEY_SPACE)
	check_eq(_focused(), "Cancel", "quitting asks first")
	var exits := _root().gui_get_focus_owner().get_parent()
	check_eq(exits.get_children().map(func(b: Button) -> String: return b.text), ["Cancel", "Quit to Title Screen", "Exit to Desktop"])
	_key(KEY_ESCAPE)
	check_eq(_focused(), "Quit")
	_key(KEY_ESCAPE)
	check_eq(screen._town, null)
	screen.free()

	var town := TownMenu.new(_at_highmere(db), CharacterArt.load_manifest())
	_root().add_child(town)
	var heard: Array[String] = []
	town.title_requested.connect(func() -> void: heard.append("title"))
	town.quit_requested.connect(func() -> void: heard.append("desktop"))
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_ENTER)
	exits = _root().gui_get_focus_owner().get_parent()
	check(heard.is_empty())
	(exits.get_child(1) as Button).pressed.emit()
	(exits.get_child(2) as Button).pressed.emit()
	check_eq(heard, ["title", "desktop"] as Array[String])
	town.free()
	_done()


func test_world_map_enters_the_current_town_and_title_screen_offers_continue() -> void:
	var db := _scratch()
	var screen := WorldScreen.new()
	screen.journey = _at_highmere(db)
	_root().add_child(screen)
	screen._select("highmere")
	check(not screen._action.disabled)
	check("Enter town" in screen._action.text, screen._action.text)
	check("Large town" in screen._title.text)
	screen._action.pressed.emit()
	check(screen._town != null and not screen._town.save_button.disabled)
	screen._town.party_button.pressed.emit()
	check(screen._menu != null and not screen._town.visible, "the party menu opens over the town")
	screen._menu.closed.emit()
	check(screen._town.visible and _root().gui_get_focus_owner() == screen._town.party_button)
	screen._town.back()
	check_eq(screen._town, null)
	screen.free()

	var title := TitleScreen.new()
	_root().add_child(title)
	check(title.continue_button.disabled and title.load_button.disabled)
	check_eq(SaveGame.write(db, 4, _at_highmere(db)), OK)
	title._refresh()
	check(not title.continue_button.disabled)
	check_eq(title.latest.slot, 4)
	check_eq(_root().gui_get_focus_owner(), title.continue_button)
	title.load_button.pressed.emit()
	check(title.page is SaveMenu)
	check(not (title.page as SaveMenu).rows[3].disabled and (title.page as SaveMenu).rows[0].disabled)
	(title.page as SaveMenu).back()
	check_eq(title.page, null)
	title.free()
	_done()
