class_name JobScreen
extends Control
## Job Assignment for one party member: the jobs they can see, what each one requires, their level
## and JP in it, and what a change does to stats, abilities, gear and looks before it happens.
## PartyScreen opens it from Change Job. The rules live in Jobs and Party; this reads them and
## sends change_job intents.
##
## Players see unlocked jobs, plus greyed-out ones a single requirement away. Developers see every
## job: debug builds (the editor and debug exports) open in dev view, which lists hidden and locked
## jobs with how players see them and lets you assign them anyway. In debug builds F2 switches
## between dev view and player view, and - and = lower or raise the chosen job's level so you can
## walk the tree. Release exports have neither, so the job tree always decides.
##
## Up and down choose a job. Enter or A assigns it. Esc, B or right-click goes back. Q/E,
## PageUp/PageDown or LB/RB move to the previous or next member whose job can change.

signal closed(member_index: int)

const ROW_HEIGHT := 52

var db: GameData
var art: CharacterArt
var party: Party
var banner := ""
var index := 0  # party.members[index] is on screen
var dev_tools := OS.is_debug_build()  # dev view and the level keys exist only in debug builds
var dev_view := OS.is_debug_build()  # every job listed and assignable

var _rows: Array[Button] = []
var _job := ""  # the job on show
var _note := ""  # what the last change did, shown until another job is chosen
var _note_color := MenuStyle.GOOD
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list_title := MenuStyle.label("", "Heading")
var _portrait := MenuStyle.Face.new(96)
var _figure := MenuStyle.Figure.new()
var _name := MenuStyle.label("", "Name")
var _now := MenuStyle.label("", "Small")
var _look := MenuStyle.label("", "Small")
var _switcher := MenuStyle.label("", "Small")
var _view := Button.new()  # the dev view switch, debug builds only
var _stats_title := MenuStyle.label("", "Heading")
var _stat_cells := {}  # stat -> [before, arrow, after, change] labels
var _detail := VBoxContainer.new()
var _status := MenuStyle.label("", "Small")
var _hints := MenuStyle.label("", "Small")


## Call before adding the screen to the tree.
func setup(data: GameData, character_art: CharacterArt, p: Party, member_index: int, banner_text: String = "") -> JobScreen:
	db = data
	art = character_art
	party = p
	index = member_index
	banner = banner_text
	return self


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = MenuStyle.make_theme()
	dev_view = dev_view and dev_tools
	_build()
	_show_member()


func member() -> Party.Member:
	return party.members[index]


# --- layout ----------------------------------------------------------------

func _build() -> void:
	var column := MenuStyle.page(self)
	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(MenuStyle.label("Job Assignment", "Title"))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(gap)
	header.add_child(_switcher)
	_view.focus_mode = FOCUS_NONE
	_view.visible = dev_tools
	_view.size_flags_vertical = SIZE_SHRINK_CENTER
	_view.add_theme_font_size_override("font_size", 16)
	_view.add_theme_color_override("font_color", MenuStyle.DEV)
	_view.add_theme_color_override("font_hover_color", MenuStyle.DEV)
	_view.pressed.connect(func() -> void: set_dev_view(not dev_view))
	header.add_child(_view)
	if banner != "":
		header.add_child(MenuStyle.badge("%s · not story content" % banner.to_upper(), MenuStyle.DEV))

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)

	var who := MenuStyle.panel(body, 360)
	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 14)
	who.add_child(id_row)
	id_row.add_child(_portrait)
	var id_col := VBoxContainer.new()
	id_col.alignment = BoxContainer.ALIGNMENT_CENTER
	id_row.add_child(id_col)
	id_col.add_child(_name)
	id_col.add_child(_now)
	_figure.custom_minimum_size = Vector2(300, 210)
	_figure.size_flags_vertical = SIZE_EXPAND_FILL
	who.add_child(_figure)
	_look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.add_child(_look)
	who.add_child(_stats_title)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 2)
	who.add_child(grid)
	for stat in Party.STATS:
		grid.add_child(MenuStyle.label(stat.to_upper() if stat.length() <= 3 else stat.capitalize(), "Small"))
		var cells := []
		for i in 4:
			var cell := MenuStyle.label("")
			cell.custom_minimum_size.x = [40, 24, 40, 56][i]
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i != 1 else HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(cell)
			cells.append(cell)
		_stat_cells[stat] = cells

	var jobs := MenuStyle.panel(body, 420)
	jobs.add_child(_list_title)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	jobs.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)

	var info := MenuStyle.panel(body)
	info.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_detail.size_flags_vertical = SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 8)
	info.add_child(_detail)
	info.add_child(HSeparator.new())
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 48
	info.add_child(_status)
	column.add_child(_hints)


# --- what's on screen ------------------------------------------------------

## The member's name and job, then their job list on `focus_job` (else their current job).
func _show_member(focus_job: String = "") -> void:
	var m := member()
	_name.text = Party.display_name(db, m)
	_now.text = "%s · Lv %d · Job Lv %d" % [Jobs.job_name(db, m.job), m.level, m.job_level]
	var order := _switchable()
	_switcher.text = "Q ◀   %d / %d   ▶ E" % [order.find(index) + 1, order.size()] if order.size() > 1 else ""
	_fill_jobs(focus_job if focus_job != "" else m.job)


## Lists the jobs this member sees, then shows `focus_job` (else the current job).
func _fill_jobs(focus_job: String) -> void:
	var m := member()
	MenuStyle.clear(_list)
	_rows.clear()
	var listed := Jobs.listed(db, m.job_levels, m.job, dev_view)
	for entry in listed:
		_add_row(entry.id, entry.state)
	MenuStyle.chain(_rows)
	_list_title.text = "%s · %d" % ["ALL JOBS" if dev_view else "JOBS", listed.size()]
	_view.text = "DEV VIEW · ALL JOBS  (F2)" if dev_view else "PLAYER VIEW  (F2)"
	var target := _row_of(focus_job)
	if target == null:
		target = _row_of(m.job)
	if target == null and not _rows.is_empty():
		target = _rows[0]
	if target != null:
		target.grab_focus()  # focusing a row shows its job
		if get_viewport().gui_get_focus_owner() != target:
			_show_job(str(target.get_meta("job")))
	_refresh_hints()


func _add_row(job_id: String, state: Jobs.State) -> void:
	var m := member()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var job_label := MenuStyle.label(Jobs.job_name(db, job_id))
	job_label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(job_label)
	if job_id == m.job:
		row.add_child(MenuStyle.badge("CURRENT", MenuStyle.GOLD))
	elif dev_view and state != Jobs.State.UNLOCKED:
		var tag := MenuStyle.badge(_state_name(state).to_upper(), MenuStyle.DEV)
		tag.tooltip_text = "How players see this job now. Dev view lets you assign it anyway."
		row.add_child(tag)
	elif state == Jobs.State.LOCKED:
		row.add_child(MenuStyle.label("Locked", "Small", MenuStyle.BAD))
	var level := MenuStyle.label("Lv %d" % m.level_in(job_id), "Small")
	level.custom_minimum_size.x = 52
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(level)
	var b := MenuStyle.row_button(row, ROW_HEIGHT)
	b.set_meta("job", job_id)
	b.disabled = state == Jobs.State.LOCKED and not dev_view
	if b.disabled:
		row.modulate.a = 0.6
	b.focus_neighbor_left = ^"."
	b.focus_neighbor_right = ^"."
	b.focus_entered.connect(_on_row_focus.bind(job_id))
	b.pressed.connect(assign.bind(job_id))
	_list.add_child(b)
	_rows.append(b)


func _row_of(job_id: String) -> Button:
	for b in _rows:
		if str(b.get_meta("job")) == job_id:
			return b
	return null


static func _state_name(state: Jobs.State) -> String:
	return ["Hidden", "Locked", "Unlocked"][state]


func _on_row_focus(job_id: String) -> void:
	if job_id != _job:
		_note = ""
	_show_job(job_id)


## The chosen job: the member's look, numbers and abilities in it, and what it takes.
func _show_job(job_id: String) -> void:
	_job = job_id
	var m := member()
	for b in _rows:
		MenuStyle.mark(b, str(b.get_meta("job")) == job_id)
	var trial := Party.as_job(db, m, job_id)
	var look := art.dressed(db, m.unit_id, job_id, trial.equipment())
	_figure.show_frames(look.frames, art.scale_of(m.unit_id))
	_look.text = look.title
	_portrait.show_face(art.dressed_face(look, "neutral", "portraits"), Party.display_name(db, m))
	_refresh_stats(m, trial)
	_fill_detail(m, job_id)
	_refresh_status(m, job_id)


func _refresh_stats(m: Party.Member, trial: Party.Member) -> void:
	var now := party.stats(db, m)
	var comparing := trial.job != m.job
	var after := party.stats(db, trial) if comparing else {}
	_stats_title.text = "STATS AS %s" % Jobs.job_name(db, trial.job).to_upper() if comparing else "STATS"
	for stat in Party.STATS:
		var cells: Array = _stat_cells[stat]
		cells[0].text = str(now[stat])
		if not comparing:
			for i in [1, 2, 3]:
				cells[i].text = ""
			continue
		var change := int(after[stat]) - int(now[stat])
		cells[1].text = "→"
		cells[2].text = str(after[stat])
		cells[3].text = "" if change == 0 else ("+%d" % change if change > 0 else "-%d" % -change)
		var tint := MenuStyle.GOOD if change > 0 else (MenuStyle.BAD if change < 0 else MenuStyle.MUTED)
		for i in [1, 2, 3]:
			cells[i].add_theme_color_override("font_color", tint)


func _fill_detail(m: Party.Member, job_id: String) -> void:
	MenuStyle.clear(_detail)
	var rec := db.get_record("jobs", job_id)
	var state := Jobs.state(db, job_id, m.job_levels, m.job)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 14)
	title.add_child(MenuStyle.label(Jobs.job_name(db, job_id), "Name"))
	if job_id == m.job:
		title.add_child(MenuStyle.badge("CURRENT", MenuStyle.GOLD))
	elif state != Jobs.State.UNLOCKED:
		title.add_child(MenuStyle.badge(_state_name(state).to_upper(), MenuStyle.DEV if dev_view else MenuStyle.BAD))
	_detail.add_child(title)
	var text := MenuStyle.label(str(rec.get("description", "")))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(text)

	var level := m.level_in(job_id)
	_detail.add_child(MenuStyle.heading("Job level"))
	if level >= Party.MAX_LEVEL:
		_detail.add_child(MenuStyle.label("Job Lv %d · Mastered" % level))
	else:
		var jp_row := HBoxContainer.new()
		jp_row.add_theme_constant_override("separation", 16)
		jp_row.add_child(MenuStyle.label("Job Lv %d" % level))
		var bar := MenuStyle.bar("JP", m.jp_in(job_id), Jobs.jp_to_next(level), "JpBar")
		bar.custom_minimum_size.x = 340
		jp_row.add_child(bar)
		jp_row.add_child(MenuStyle.label("to Job Lv %d" % (level + 1), "Small"))
		_detail.add_child(jp_row)

	_detail.add_child(MenuStyle.heading("Requirements"))
	var reqs := Jobs.requirements(db, job_id, m.job_levels)
	if reqs.is_empty():
		_detail.add_child(MenuStyle.label("None. A starting job.", "", MenuStyle.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	for r in reqs:
		grid.add_child(MenuStyle.label("%s · Job Lv %d" % [Jobs.job_name(db, r.job), r.level]))
		var have := MenuStyle.label("Met" if r.met else "Lv %d / %d" % [r.have, r.level], "", MenuStyle.GOOD if r.met else MenuStyle.BAD)
		grid.add_child(have)
	_detail.add_child(grid)

	_detail.add_child(MenuStyle.heading("Abilities"))
	var learned := BattleUnit.learned_skills(db, job_id, level)
	var names := PackedStringArray()
	for id in learned:
		var ab := db.get_record("abilities", id)
		var cost := int(ab.get("mp_cost", 0))
		names.append(str(ab.get("name", id)) + (" (%d MP)" % cost if cost > 0 else ""))
	var known := MenuStyle.label(", ".join(names) if not names.is_empty() else "None learned yet", "", Color.TRANSPARENT if not names.is_empty() else MenuStyle.MUTED)
	known.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(known)
	var next := _next_unlock(job_id, level)
	if next > 0:
		_detail.add_child(MenuStyle.label("Next ability at Job Lv %d" % next, "Small"))

	var off: Array[Dictionary] = []
	if job_id != m.job:
		off = Party.gear_off_for(db, m, job_id)
	if not off.is_empty():
		_detail.add_child(MenuStyle.heading("Goes back to the stash"))
		for o: Dictionary in off:
			var line := HBoxContainer.new()
			line.add_child(MenuStyle.item_name(art, db.get_record("items", o.item)))
			line.add_child(MenuStyle.label(str(o.reason), "Small"))
			_detail.add_child(line)


## The lowest Job Lv above `level` at which job_id teaches something, or 0.
func _next_unlock(job_id: String, level: int) -> int:
	var next := 0
	for id: Variant in db.get_record("jobs", job_id).get("abilities", []):
		var at := int(db.get_record("abilities", str(id)).get("unlock_level", 1))
		if at > level and (next == 0 or at < next):
			next = at
	return next


func _refresh_status(m: Party.Member, job_id: String) -> void:
	var state := Jobs.state(db, job_id, m.job_levels, m.job)
	var problem := Party.job_problem(db, m, job_id, dev_view)
	var text := ""
	var color := MenuStyle.MUTED
	if _note != "":
		text = _note
		color = _note_color
	elif job_id == m.job:
		text = "Current job."
	elif problem != "":
		text = problem
		color = MenuStyle.BAD
	elif state != Jobs.State.UNLOCKED:
		var left := Jobs.missing_text(db, job_id, m.job_levels)
		text = "Players %s this job yet (needs %s). Dev view lets you assign it." % ["can't see" if state == Jobs.State.HIDDEN else "can't take", left]
		color = MenuStyle.DEV
	else:
		text = "Enter / A makes %s a %s." % [Party.display_name(db, m), Jobs.job_name(db, job_id)]
	_status.text = text
	_status.add_theme_color_override("font_color", color)


func _refresh_hints() -> void:
	var text := "↑↓ Choose job   ·   Enter / A  Assign   ·   Esc / B  Back   ·   Q/E  Member"
	if dev_tools:
		text += "   ·   F2  %s   ·   − / =  Job Lv (dev)" % ("Player view" if dev_view else "Dev view")
	_hints.text = text


# --- intents ---------------------------------------------------------------

## Makes job_id the member's job when the rules allow it (any job in dev view). Gear the new job
## can't use goes back to the stash, and the note says so.
func assign(job_id: String) -> bool:
	var m := member()
	var off := Party.gear_off_for(db, m, job_id)
	if not party.change_job(db, m, job_id, dev_view):
		return false
	var who := Party.display_name(db, m)
	_note = "%s is now a %s." % [who, Jobs.job_name(db, job_id)]
	if not off.is_empty():
		var names := PackedStringArray()
		for o: Dictionary in off:
			names.append(str(db.get_record("items", o.item).get("name", o.item)))
		_note += " Back to the stash: %s." % ", ".join(names)
	_note_color = MenuStyle.GOOD
	_show_member(job_id)
	return true


## Dev view on: every job listed and assignable. Off: exactly what players see.
func set_dev_view(on: bool) -> void:
	dev_view = on and dev_tools
	_note = ""
	_fill_jobs(_job)


## Debug builds: raise or lower the chosen job's level to walk the tree.
func dev_level(delta: int) -> void:
	if not dev_tools or _job == "":
		return
	var m := member()
	m.set_job_level(_job, m.level_in(_job) + delta)
	_note = "Dev: %s set to Job Lv %d for %s." % [Jobs.job_name(db, _job), m.level_in(_job), Party.display_name(db, m)]
	_note_color = MenuStyle.DEV
	_show_member(_job)


## Members whose job the player may change, in roster order.
func _switchable() -> Array[int]:
	var out: Array[int] = []
	for i in party.members.size():
		if not party.members[i].gear_locked:
			out.append(i)
	return out


func switch_member(delta: int) -> void:
	var order := _switchable()
	if order.size() < 2:
		return
	index = order[posmod(order.find(index) + delta, order.size())]
	_note = ""
	_show_member()


func back() -> void:
	closed.emit(index)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif event.is_action_pressed("menu_prev") or event.is_action_pressed("menu_next"):
		get_viewport().set_input_as_handled()
		switch_member(-1 if event.is_action_pressed("menu_prev") else 1)
	elif dev_tools and event is InputEventKey and event.pressed:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_F2 and not event.is_echo():
			get_viewport().set_input_as_handled()
			set_dev_view(not dev_view)
		elif key in [KEY_MINUS, KEY_KP_SUBTRACT, KEY_EQUAL, KEY_KP_ADD]:
			get_viewport().set_input_as_handled()
			dev_level(-1 if key in [KEY_MINUS, KEY_KP_SUBTRACT] else 1)


## Right-click goes back from anywhere on the page, even over a button.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		back()
