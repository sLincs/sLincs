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
## The arrow keys turn the dais to bring the next job to the front. Enter or A assigns it. Esc, B or right-click goes back. Q/E,
## PageUp/PageDown or LB/RB move to the previous or next member whose job can change.

signal closed(member_index: int)

const TILE := Vector2(170, 226)  # one job on the dais: the figure, its name and tag
const FEET := 162.0  # boots below the tile top
const CROWDED := 10  # more jobs than this on the dais: only the chosen one shows its name

var db: GameData
var art: CharacterArt
var party: Party
var banner := ""
var index := 0  # party.members[index] is on screen
var dev_tools := OS.is_debug_build()  # dev view and the level keys exist only in debug builds
var dev_view := OS.is_debug_build()  # every job listed and assignable

var _rows: Array[Button] = []  # one tile per listed job, in tree order
var _job := ""  # the job on show
var _note := ""  # what the last change did, shown until another job is chosen
var _note_color := MenuStyle.GOOD
var _ring := JobRing.new()
var _booth := FigureBooth.new()  # photographs each job's look from the 3D battle model
var _pointer := MenuStyle.Pointer.new()
var _list_title := MenuStyle.label("", "Heading")
var _portrait := MenuStyle.Face.new(116)
var _level := MenuStyle.label("")
var _bars := VBoxContainer.new()
var _name := MenuStyle.label("", "Name")
var _now := MenuStyle.label("")
var _switcher := MenuStyle.label("", "Small")
var _tabs: Array[Button] = []
var _plate_level := MenuStyle.label("", "Small")
var _plate_job := MenuStyle.label("")
var _view := Button.new()  # the dev view switch, debug builds only
var _stats_title := MenuStyle.label("", "Heading")
var _stat_cells := {}  # stat -> [before, arrow, after, change] labels
var _detail := VBoxContainer.new()
var _detail_scroll := ScrollContainer.new()  # holds _detail; scrolls only when it overflows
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
	add_child(_booth.setup(db, art))
	_build()
	_show_member()


func member() -> Party.Member:
	return party.members[index]


# --- layout ----------------------------------------------------------------

## Top: member tabs in the corners, the member's level, HP, MP and JP on the left and their name
## card on the right. Middle: every listed job stands on a stone dais as the member would look
## in it, beside the chosen job's details. Under the dais a plate names the chosen job and shows
## what it does to each stat.
func _build() -> void:
	var column := MenuStyle.page(self, true)
	var top := HBoxContainer.new()
	column.add_child(top)
	top.add_child(_tab("◀  Q", -1))
	top.add_child(_gap())
	top.add_child(MenuStyle.label("Job Assignment", "Title"))
	_view.focus_mode = FOCUS_NONE
	_view.visible = dev_tools
	_view.size_flags_vertical = SIZE_SHRINK_CENTER
	_view.add_theme_font_size_override("font_size", 16)
	_view.add_theme_color_override("font_color", MenuStyle.DEV)
	_view.add_theme_color_override("font_hover_color", MenuStyle.DEV)
	_view.pressed.connect(func() -> void: set_dev_view(not dev_view))
	top.add_child(_view)
	if banner != "":
		top.add_child(MenuStyle.badge("%s · not story content" % banner.to_upper(), MenuStyle.DEV))
	top.add_child(_gap())
	top.add_child(_tab("E  ▶", 1))

	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 22)
	column.add_child(strip)
	strip.add_child(_portrait)
	var vitals := VBoxContainer.new()
	vitals.alignment = BoxContainer.ALIGNMENT_CENTER
	vitals.custom_minimum_size.x = 380
	strip.add_child(vitals)
	_level.add_theme_font_size_override("font_size", 26)
	vitals.add_child(_level)
	vitals.add_child(_bars)
	strip.add_child(_gap())
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MenuStyle.Leather.new(MenuStyle.CARD, 16, 10))
	card.custom_minimum_size = Vector2(540, 0)
	card.size_flags_vertical = SIZE_SHRINK_CENTER
	strip.add_child(card)
	var card_col := VBoxContainer.new()
	card_col.add_theme_constant_override("separation", 2)
	card.add_child(card_col)
	var name_row := HBoxContainer.new()
	card_col.add_child(name_row)
	_name.theme_type_variation = "CardName"
	name_row.add_child(_name)
	name_row.add_child(_gap())
	_switcher.size_flags_vertical = SIZE_SHRINK_CENTER
	name_row.add_child(_switcher)
	_now.add_theme_font_size_override("font_size", 22)
	card_col.add_child(_now)

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	column.add_child(body)
	var stage := VBoxContainer.new()
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 8)
	body.add_child(stage)
	_ring.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_child(_ring)
	_ring.add_child(_list_title)
	stage.add_child(_build_plate())

	var info := MenuStyle.panel(body, 500)
	# Long details scroll inside the panel instead of stretching the page; the bar shows only
	# when they don't fit. The mouse wheel or the right stick scrolls it.
	_detail_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	info.add_child(_detail_scroll)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 8)
	_detail_scroll.add_child(_detail)
	info.add_child(HSeparator.new())
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 48
	info.add_child(_status)
	_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hints)
	add_child(_pointer)


## The plate under the dais: the chosen job and its look, then each stat now → in that job.
func _build_plate() -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", MenuStyle.Leather.new(MenuStyle.CARD, 14, 10))
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	plate.add_child(row)
	var caption := VBoxContainer.new()
	caption.custom_minimum_size.x = 200
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 0)
	row.add_child(caption)
	caption.add_child(_plate_level)
	_plate_job.theme_type_variation = "CardName"
	caption.add_child(_plate_job)
	row.add_child(VSeparator.new())
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 2)
	row.add_child(stats)
	stats.add_child(_stats_title)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	stats.add_child(strip)
	for stat in Party.STATS:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 64
		col.add_theme_constant_override("separation", 0)
		strip.add_child(col)
		var cells := []
		for i in 4:
			cells.append(MenuStyle.label("", "Small" if i == 3 else ""))
		var caption_label := MenuStyle.label(stat.to_upper() if stat.length() <= 3 else stat.capitalize(), "Small")
		var after := HBoxContainer.new()
		after.alignment = BoxContainer.ALIGNMENT_CENTER
		after.add_theme_constant_override("separation", 2)
		after.add_child(cells[1])
		after.add_child(cells[2])
		for l: Label in [caption_label, cells[0], cells[3]]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(caption_label)
		col.add_child(cells[0])
		col.add_child(after)
		col.add_child(cells[3])
		cells[2].custom_minimum_size.x = 0
		_stat_cells[stat] = cells
	return plate


## A corner tab that moves to the previous (-1) or next (1) member, as in the party menu.
func _tab(text: String, delta: int) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "MenuTab"
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.x = 96
	b.pressed.connect(switch_member.bind(delta))
	_tabs.append(b)
	return b


static func _gap() -> Control:
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	return gap


# --- what's on screen ------------------------------------------------------

## The member's name and job, then their job list on `focus_job` (else their current job).
func _show_member(focus_job: String = "") -> void:
	var m := member()
	_name.text = Party.display_name(db, m)
	_now.text = "%s · Lv %d · Job Lv %d" % [Jobs.job_name(db, m.job), m.level, m.job_level]
	var look := art.dressed(db, m.unit_id, m.job, m.equipment())
	_portrait.show_face(art.dressed_face(look, "neutral", "portraits"), _name.text)
	_level.text = "Lv %d" % m.level
	MenuStyle.clear(_bars)
	var stats := party.stats(db, m)
	var jp := MenuStyle.bar("JP", m.jp_in(m.job), Jobs.jp_to_next(m.job_level), "JpBar")
	if m.job_level >= Jobs.MAX_LEVEL:
		jp = MenuStyle.bar("JP", 1, 1, "JpBar")
	for row: HBoxContainer in [MenuStyle.bar("HP", stats.hp, stats.hp, "HpBar"), MenuStyle.bar("MP", stats.mp, stats.mp, "MpBar"), jp]:
		_bars.add_child(row)
	var order := _switchable()
	_switcher.text = "%d / %d" % [order.find(index) + 1, order.size()] if order.size() > 1 else ""
	for tab in _tabs:
		tab.visible = order.size() > 1
	_fill_jobs(focus_job if focus_job != "" else m.job)


## Lists the jobs this member sees, then shows `focus_job` (else the current job).
func _fill_jobs(focus_job: String) -> void:
	var m := member()
	for b in _rows:
		_ring.remove_child(b)
		b.queue_free()
	_rows.clear()
	var listed := Jobs.listed(db, m.job_levels, m.job, dev_view)
	for entry in listed:
		_add_row(entry.id, entry.state)
	MenuStyle.chain(_rows)
	for i in _rows.size():
		var b := _rows[i]
		b.focus_neighbor_left = b.focus_neighbor_top
		b.focus_neighbor_right = b.focus_neighbor_bottom
	_ring.arrange(_rows)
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


## One job on the dais: the member in its battle outfit, its name, their level in it and a tag.
## The figure is a photo of the 3D model with the gear they would keep, so the nine shared jobs
## show their blue uniforms. Locked jobs stand in shadow; jobs players can't see yet are faint
## (dev view only).
func _add_row(job_id: String, state: Jobs.State) -> void:
	var m := member()
	var b := Button.new()
	b.theme_type_variation = "UnitTile"
	b.size = TILE
	b.set_meta("job", job_id)
	b.mouse_filter = MOUSE_FILTER_IGNORE  # Moving tiles must never steal focus from the selectors.
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	b.add_child(col)
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var figure := MenuStyle.Figure.new()
	figure.size_flags_vertical = SIZE_EXPAND_FILL
	_booth.photograph(party.battle_unit(db, party.preview_job(db, m, job_id)), figure)
	col.add_child(figure)
	var job_label := MenuStyle.label(Jobs.job_name(db, job_id))
	job_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	job_label.add_theme_font_size_override("font_size", 18)
	if state == Jobs.State.LOCKED and not dev_view:
		job_label.modulate.a = 0.6
	var caption := VBoxContainer.new()  # name and tag, hidden off focus when the dais is crowded
	caption.add_theme_constant_override("separation", 0)
	col.add_child(caption)
	b.set_meta("caption", caption)
	caption.add_child(job_label)
	var tags := HBoxContainer.new()
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.custom_minimum_size.y = 24
	caption.add_child(tags)
	if job_id == m.job:
		tags.add_child(MenuStyle.badge("CURRENT", MenuStyle.GOLD))
	elif dev_view and state != Jobs.State.UNLOCKED:
		var tag := MenuStyle.badge(_state_name(state).to_upper(), MenuStyle.DEV)
		tags.add_child(tag)
	elif state == Jobs.State.LOCKED:
		tags.add_child(MenuStyle.badge("Locked", MenuStyle.BAD))
	if state == Jobs.State.LOCKED:
		figure.modulate = Color(0.16, 0.12, 0.1, 0.9)
	elif state == Jobs.State.HIDDEN:
		figure.modulate.a = 0.5
	b.disabled = state == Jobs.State.LOCKED and not dev_view
	MenuStyle.pass_mouse(b)
	b.focus_entered.connect(_on_row_focus.bind(job_id))
	b.pressed.connect(assign.bind(job_id))
	_ring.add_child(b)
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
	var tile := _row_of(job_id)
	_ring.select(tile)
	var crowded := _rows.size() > CROWDED
	for b in _rows:
		(b.get_meta("caption") as Control).modulate.a = 1.0 if not crowded or b == tile else 0.0
	if tile != null:
		_pointer.follow(tile, JobRing.point_at())
	var level := m.level_in(job_id)
	_plate_level.text = "Job Lv %d%s" % [level, " · Mastered" if level >= Jobs.MAX_LEVEL else ""]
	_plate_job.text = Jobs.job_name(db, job_id)
	_refresh_stats(m, party.preview_job(db, m, job_id))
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
	_detail_scroll.scroll_vertical = 0  # each job's details start at the top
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
	if level >= Jobs.MAX_LEVEL:
		_detail.add_child(MenuStyle.label("Job Lv %d · Mastered" % level))
	else:
		var jp_row := HBoxContainer.new()
		jp_row.add_theme_constant_override("separation", 16)
		jp_row.add_child(MenuStyle.label("Job Lv %d" % level))
		var bar := MenuStyle.bar("JP", m.jp_in(job_id), Jobs.jp_to_next(level), "JpBar")
		bar.custom_minimum_size.x = 160
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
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
	var on: Array[Dictionary] = []
	if job_id != m.job:
		off = Party.gear_off_for(db, m, job_id)
		on = party.gear_on_for(db, m, job_id)
	if not off.is_empty():
		_detail.add_child(MenuStyle.heading("Goes back to the stash"))
		for o: Dictionary in off:
			var line := HBoxContainer.new()
			line.add_child(MenuStyle.item_name(art, db.get_record("items", o.item)))
			var reason := MenuStyle.label(str(o.reason), "Small")
			reason.size_flags_horizontal = SIZE_EXPAND_FILL
			reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_child(reason)
			_detail.add_child(line)
	if not on.is_empty():
		_detail.add_child(MenuStyle.heading("Equips from the stash"))
		for o: Dictionary in on:
			var line := HBoxContainer.new()
			line.add_child(MenuStyle.item_name(art, db.get_record("items", o.item)))
			line.add_child(MenuStyle.label(Items.slot_name(str(o.slot)), "Small"))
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
	var text := "←→ Choose job   ·   Enter / A  Assign   ·   Esc / B  Back   ·   Q/E  Member"
	if dev_tools:
		text += "   ·   F2  %s   ·   − / =  Job Lv (dev)" % ("Player view" if dev_view else "Dev view")
	_hints.text = text


# --- intents ---------------------------------------------------------------

## Makes job_id the member's job when the rules allow it (any job in dev view). Gear the new job
## can't use goes back to the stash, the best stash gear fills the empty slots, and the note says
## both.
func assign(job_id: String) -> bool:
	var m := member()
	var off := Party.gear_off_for(db, m, job_id)
	var on := party.gear_on_for(db, m, job_id)
	if not party.change_job(db, m, job_id, dev_view):
		return false
	var who := Party.display_name(db, m)
	_note = "%s is now a %s." % [who, Jobs.job_name(db, job_id)]
	if not off.is_empty():
		_note += " Back to the stash: %s." % _item_names(off)
	if not on.is_empty():
		_note += " Equipped: %s." % _item_names(on)
	_note_color = MenuStyle.GOOD
	_show_member(job_id)
	return true


func _item_names(entries: Array[Dictionary]) -> String:
	var names := PackedStringArray()
	for o: Dictionary in entries:
		names.append(str(db.get_record("items", o.item).get("name", o.item)))
	return ", ".join(names)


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
	elif event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == JOY_AXIS_RIGHT_Y:
		var tilt := (event as InputEventJoypadMotion).axis_value
		if absf(tilt) > 0.3:
			get_viewport().set_input_as_handled()
			_detail_scroll.scroll_vertical += int(tilt * 40)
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


## The turntable the jobs stand round: a raised oval of fieldstones (stone_path.gdshader) that
## turns to bring the chosen job to the front, with the nearer jobs larger and drawn over the
## farther ones, and a gold glow under the chosen job.
class JobRing:
	extends Control
	const FRONT := 1.22  # scale of the job at the front of the turntable
	const BACK := 0.7  # scale at the back
	const TURN := 7.0  # how quickly the turntable catches up with the choice
	var tiles: Array[Button] = []
	var selected: Button
	var spin := 0.0  # slots turned: the tile with this index stands at the front
	var _goal := 0.0
	var _snap := true  # the next choice jumps straight to the front (new list or member)
	var _stones := ColorRect.new()  # the stone turntable, under everything
	var _marks := Control.new()  # the glow under the chosen job, over the stones

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/party/stone_path.gdshader")
		_stones.material = m
		for layer: Control in [_stones, _marks]:
			layer.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(layer)
			layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_marks.draw.connect(_draw_marks)
		resized.connect(_layout)

	## Turns the turntable until `tile` stands at the front, the short way round.
	func select(tile: Button) -> void:
		selected = tile
		var i := tiles.find(tile)
		if i < 0:
			return
		var n := float(tiles.size())
		_goal = spin + wrapf(i - spin, -n * 0.5, n * 0.5)
		if _snap:
			spin = _goal
			_snap = false
		_layout()

	## Puts `list` on the turntable in order round it, the first after the current choice.
	func arrange(list: Array[Button]) -> void:
		tiles = list
		_snap = true
		_layout()

	## Where a tile at turntable slot `index` stands now and how large: the front is straight
	## toward the viewer, and the next slots run round to the right.
	func _layout() -> void:
		var n := tiles.size()
		var radii := _radii()
		var crowd := clampf(8.0 / maxf(1, n), 0.72, 1.0)
		var order: Array[Button] = []
		for i in n:
			var tile := tiles[i]
			var angle := PI * 0.5 - (i - spin) * TAU / maxf(1, n)
			var depth := (sin(angle) + 1.0) * 0.5  # 0 at the back, 1 at the front
			tile.scale = Vector2.ONE * lerpf(BACK, FRONT, depth * depth) * lerpf(crowd, 1.0, depth * depth)
			tile.pivot_offset = Vector2(TILE.x * 0.5, FEET)
			tile.position = center() + Vector2(cos(angle), sin(angle)) * radii - tile.pivot_offset
			tile.set_meta("depth", depth)
			order.append(tile)
		order.sort_custom(func(a: Button, b: Button) -> bool: return a.get_meta("depth") < b.get_meta("depth"))
		for i in order.size():
			if order[i].get_index() != 2 + i:
				move_child(order[i], 2 + i)  # after the stones and the marks
		var m := _stones.material as ShaderMaterial
		m.set_shader_parameter("rect_size", size)
		m.set_shader_parameter("center", center())
		m.set_shader_parameter("radii", radii + Vector2(TILE.x * 0.45, 22))
		m.set_shader_parameter("spin", spin * TAU / maxf(1, n))
		_marks.queue_redraw()

	func _process(delta: float) -> void:
		if is_equal_approx(spin, _goal):
			return
		spin = _goal if absf(_goal - spin) < 0.002 else lerpf(spin, _goal, minf(1.0, delta * TURN))
		_layout()

	## Where the front job's pointer goes, from the tile's own top left corner.
	static func point_at() -> Vector2:
		var pivot := Vector2(TILE.x * 0.5, FEET)
		return pivot + (Vector2(34, FEET * 0.5) - pivot) * FRONT

	func center() -> Vector2:
		return Vector2(size.x * 0.5, FEET * BACK + _radii().y)

	## Where the boots stand: as wide as the stage allows, and tall enough that the back job's
	## head and the front job's name both fit.
	func _radii() -> Vector2:
		return Vector2(clampf(size.x * 0.5 - TILE.x * 0.45, 120, 540), maxf(50, (size.y - FEET * BACK - (TILE.y - FEET) * FRONT) * 0.5))

	func _draw_marks() -> void:
		if is_instance_valid(selected):
			var feet := selected.position + selected.pivot_offset
			_oval(feet, Vector2(62, 19) * selected.scale.x, Color(MenuStyle.GOLD, 0.28))
			_ring(feet, Vector2(62, 19) * selected.scale.x, MenuStyle.GOLD, 2.0)

	func _oval(c: Vector2, r: Vector2, color: Color) -> void:
		_marks.draw_colored_polygon(_points(c, r), color)

	func _ring(c: Vector2, r: Vector2, color: Color, width: float) -> void:
		var p := _points(c, r)
		p.append(p[0])
		_marks.draw_polyline(p, color, width, true)

	static func _points(c: Vector2, r: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 64:
			var a := i * TAU / 64.0
			out.append(c + Vector2(cos(a), sin(a)) * r)
		return out
