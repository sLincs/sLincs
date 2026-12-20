extends TestCase
## Job Assignment: what players and developers see, greyed-out jobs, assigning, dev keys and
## member keys.


func _mount() -> PartyScreen:
	var db := GameData.load_all()
	var party := Party.create(db, ["lincs", "imani", "pip", "lys", "odran"], {"glory_helm": 1, "bronze_square_shield": 1})
	var screen := PartyScreen.new().setup(db, CharacterArt.load_manifest(), party)
	_root().add_child(screen)
	return screen


## Job Assignment for one member, in player view unless `dev`.
func _open(screen: PartyScreen, i: int, dev: bool = false) -> JobScreen:
	var jobs := screen.open_jobs(i)
	jobs.set_dev_view(dev)
	return jobs


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _press(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		_root().push_input(ev)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = down
		_root().push_input(ev)


func _focus() -> Control:
	return _root().gui_get_focus_owner()


static func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for child in node.get_children():
		if child is Label:
			out.append((child as Label).text)
		out.append(_texts(child))
	return "\n".join(out)


static func _rows(jobs: JobScreen) -> Array:
	return jobs._rows.map(func(b: Button) -> String: return str(b.get_meta("job")))


func test_change_job_opens_job_assignment_and_esc_returns() -> void:
	var screen := _mount()
	_press("ui_accept")
	_press("ui_right")
	check(_focus() == screen._actions[1], "Change Job")
	_press("ui_accept")
	var jobs := screen._jobs
	check(jobs != null and not screen._home.visible, "Job Assignment replaces the party page")
	check(_focus() == jobs._row_of("squire"), "opens on the current job")
	check_eq([jobs._name.text, jobs._now.text], ["Lincs", "Squire · Lv 1 · Job Lv 1"])
	check_eq(jobs._status.text, "Current job.")
	check_eq(jobs._stats_title.text, "STATS")
	_press("ui_cancel")
	check(screen._jobs == null and screen._home.visible, "Esc closes it")
	check(_focus() == screen._actions[1], "back on Change Job")
	screen.free()


func test_player_view_lists_only_what_the_tree_allows() -> void:
	var screen := _mount()
	var jobs := _open(screen, 0)
	check_eq(_rows(jobs), ["squire", "chemist", "priest"], "a new Squire sees Squire, Chemist and Priest")
	check_eq(jobs._list_title.text, "JOBS · 3")
	check("CURRENT" in _texts(jobs._row_of("squire")))
	check("PLAYER VIEW" in jobs._view.text)
	_press("ui_down")
	check(_focus() == jobs._row_of("chemist") and jobs._job == "chemist")
	check_eq(jobs._stats_title.text, "STATS AS CHEMIST")
	var hp: Array = jobs._stat_cells["hp"]
	check_eq([hp[0].text, hp[1].text, hp[2].text, hp[3].text], ["40", "→", "30", "-10"])
	var detail := _texts(jobs._detail)
	for phrase in ["Chemist", "Job Lv 1", "0/100", "None. A starting job.", "None learned yet", "Next ability at Job Lv 3"]:
		check(phrase in detail, phrase)
	check_eq(jobs._status.text, "Enter / A makes Lincs a Chemist.")
	screen.free()


func test_locked_jobs_show_greyed_out_with_what_they_need() -> void:
	var screen := _mount()
	var lincs := screen.party.member("lincs")
	lincs.set_job_level("squire", 5)
	var jobs := _open(screen, 0)
	check_eq(_rows(jobs), ["squire", "chemist", "priest", "wizard", "knight", "brawler", "thief"], "one requirement left: listed")
	var knight := jobs._row_of("knight")
	check(knight.disabled and "Locked" in _texts(knight), "greyed out and marked Locked")
	knight.grab_focus()
	check_eq(jobs._status.text, "Requires Chemist Job Lv 5.")
	var detail := _texts(jobs._detail)
	for phrase in ["LOCKED", "Squire · Job Lv 5", "Met", "Chemist · Job Lv 5", "Lv 1 / 5"]:
		check(phrase in detail, phrase)
	_press("ui_accept")
	check_eq(lincs.job, "squire", "a locked job can't be assigned")
	check(not jobs.assign("knight"))
	screen.free()


func test_assigning_a_job_returns_gear_and_updates_both_screens() -> void:
	var screen := _mount()
	var party := screen.party
	var lys := party.member("lys")
	check(party.equip(screen.db, lys, "head", "glory_helm"))
	var jobs := _open(screen, 3)
	jobs._row_of("chemist").grab_focus()
	var detail := _texts(jobs._detail)
	check("GOES BACK TO THE STASH" in detail and "Glory Helm" in detail and "Requires Squire." in detail, detail)
	check("EQUIPS FROM THE STASH" in detail and "Bronze Square Shield" in detail, "the best stash gear the Chemist can wear")
	_press("ui_accept")
	check_eq(lys.job, "chemist")
	check_eq(party.owned("glory_helm"), 1)
	check_eq(jobs._status.text, "Lys is now a Chemist. Back to the stash: Practice Sword, Glory Helm. Equipped: Bronze Square Shield, Leather Cap.")
	check("CURRENT" in _texts(jobs._row_of("chemist")) and not "CURRENT" in _texts(jobs._row_of("squire")))
	check(_focus() == jobs._row_of("chemist"), "stays on the new job")
	check_eq(jobs._now.text, "Chemist · Lv 1 · Job Lv 1")
	_press("ui_cancel")
	check("Chemist · Lv 1 · Job Lv 1" in screen._job.text, "the party screen shows the new job")
	screen.free()


func test_dev_view_lists_every_job_and_assigns_any() -> void:
	var screen := _mount()
	var jobs := screen.open_jobs(2)
	check(jobs.dev_tools and jobs.dev_view, "debug builds open in dev view")
	check_eq(_rows(jobs), ["squire", "chemist", "priest", "wizard", "knight", "fletcher", "brawler", "white_mage", "time_caster", "thief", "white_knight", "archer", "ninja", "warlock", "saint", "black_knight", "lancer", "monk", "ranger", "warden", "samurai", "assassin", "gunslinger"])
	check_eq(jobs._list_title.text, "ALL JOBS · 23")
	check("DEV VIEW" in jobs._view.text and "F2" in jobs._hints.text)
	check("HIDDEN" in _texts(jobs._row_of("white_knight")) and not jobs._row_of("white_knight").disabled)
	jobs._row_of("white_knight").grab_focus()
	check_eq(jobs._status.text, "Players can't see this job yet (needs Priest Job Lv 6, Knight Job Lv 6, Chemist Job Lv 5, Squire Job Lv 5). Dev view lets you assign it.")
	_press("ui_accept")
	check_eq(screen.party.member("pip").job, "white_knight", "dev view assigns any job")
	jobs.set_dev_view(false)
	check_eq(_rows(jobs), ["squire", "chemist", "priest", "white_knight"], "players see the current job too")
	screen.free()


func test_dev_keys_switch_views_and_walk_the_tree() -> void:
	var screen := _mount()
	var jobs := screen.open_jobs(0)
	var lincs := screen.party.member("lincs")
	_key(KEY_F2)
	check(not jobs.dev_view and "PLAYER VIEW" in jobs._view.text)
	check_eq(_rows(jobs), ["squire", "chemist", "priest"])
	_key(KEY_EQUAL)
	_key(KEY_EQUAL)
	check_eq(lincs.job_level, 3)
	check_eq(jobs._status.text, "Dev: Squire set to Job Lv 3 for Lincs.")
	check(_focus() == jobs._row_of("squire"), "stays on the job")
	check(jobs._row_of("wizard") != null and jobs._row_of("wizard").disabled, "Squire Lv 3: the Wizard shows, greyed out")
	_press("ui_down")
	_key(KEY_EQUAL)
	_key(KEY_KP_ADD)
	check_eq(lincs.level_in("chemist"), 3)
	check(not jobs._row_of("wizard").disabled, "Chemist Lv 3: the Wizard unlocks")
	_key(KEY_MINUS)
	check(jobs._row_of("wizard").disabled, "back to Chemist Lv 2")
	_key(KEY_F2)
	check(jobs.dev_view and jobs._rows.size() == 23)
	screen.free()


func test_release_builds_always_follow_the_tree() -> void:
	var db := GameData.load_all()
	var party := Party.create(db, ["lincs"])
	var jobs := JobScreen.new().setup(db, CharacterArt.load_manifest(), party, 0)
	jobs.dev_tools = false
	_root().add_child(jobs)
	check(not jobs.dev_view and not jobs._view.visible)
	check_eq(_rows(jobs), ["squire", "chemist", "priest"])
	_key(KEY_F2)
	_key(KEY_EQUAL)
	check(not jobs.dev_view and party.member("lincs").job_level == 1, "no dev keys")
	check(not "F2" in jobs._hints.text)
	jobs.set_dev_view(true)
	check(not jobs.dev_view, "dev view needs a debug build")
	jobs.free()


func test_member_keys_skip_story_locked_members() -> void:
	var screen := _mount()
	var jobs := _open(screen, 3)
	check_eq(jobs._switcher.text, "4 / 4", "Odran's job is story-locked")
	_press("menu_next")
	check_eq([jobs.index, jobs._name.text], [0, "Lincs"])
	check(_focus() == jobs._row_of("squire"))
	_press("menu_prev")
	check_eq(jobs.index, 3)
	_press("ui_cancel")
	check_eq(screen._index, 3, "the party screen shows whoever Job Assignment ended on")
	screen.free()


func test_the_dais_turns_the_chosen_job_to_the_front() -> void:
	var screen := _mount()
	var jobs := _open(screen, 0)
	var ring := jobs._ring
	check_eq(ring.spin, 0.0, "opens with the current job in front")
	_press("ui_right")
	check(_focus() == jobs._row_of("chemist") and ring.selected == jobs._row_of("chemist"))
	check(ring.spin < 1.0, "turns over a few frames, not at once")
	for i in 60:
		ring._process(1.0 / 60.0)
	check_eq(ring.spin, 1.0, "Chemist ends at the front")
	check(ring.tiles[1].scale.x > ring.tiles[0].scale.x, "the front job stands largest")
	_press("ui_left")
	_press("ui_left")
	for i in 60:
		ring._process(1.0 / 60.0)
	check_eq(fposmod(ring.spin, 3.0), 2.0, "Priest, the last job, ends at the front")
	check(absf(ring.spin - 1.0) <= 1.5, "turned the short way round")
	screen.free()


func test_long_details_scroll_inside_the_panel_instead_of_stretching_the_page() -> void:
	var screen := _mount()
	var jobs := _open(screen, 0, true)
	var rec: Dictionary = jobs.db.get_record("jobs", "white_knight")
	var before: String = rec.description
	rec.description = "Guards allies, mends wounds and brings back the fallen. ".repeat(12)
	jobs._row_of("white_knight").grab_focus()
	check(jobs._detail.get_combined_minimum_size().y > 600, "the details are taller than the panel")
	check(jobs._detail_scroll.get_combined_minimum_size().y < 100, "but the panel doesn't grow to fit them")
	check_eq(jobs._detail_scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO, "a bar only when needed")
	jobs._detail_scroll.scroll_vertical = 200
	jobs._row_of("squire").grab_focus()
	check_eq(jobs._detail_scroll.scroll_vertical, 0, "the next job starts at the top")
	rec.description = before
	screen.free()


func test_mouse_cannot_turn_or_assign_the_job_wheel() -> void:
	var screen := _mount()
	var jobs := _open(screen, 0)
	var tile := jobs._row_of("chemist")
	jobs._ring.size = Vector2(700, 400)
	jobs._ring.global_position = Vector2(40, 60)
	check_eq(tile.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var motion := InputEventMouseMotion.new()
	motion.position = tile.get_global_rect().get_center()
	_root().push_input(motion, true)
	check_eq(jobs._job, "squire", "hover leaves the selected job alone")
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = motion.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		_root().push_input(click, true)
	check_eq(jobs.member().job, "squire", "clicking cannot assign a job")
	check(_focus() == jobs._row_of("squire"))
	_press("ui_right")
	_press("ui_accept")
	check_eq(jobs.member().job, "chemist", "keyboard assignment still works")
	screen.free()
