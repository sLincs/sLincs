extends TestCase
## The party and equipment screens: what they list and grey out, keys, and the live preview.

const SAMPLE := PartyScreen.SAMPLE


func _mount(stash: bool = true, roster: PackedStringArray = []) -> PartyScreen:
	var db := GameData.load_all()
	var party := Party.load_start(db, SAMPLE) if roster.is_empty() else Party.create(db, roster, {"iron_blade": 1})
	if not stash:
		party.inventory.clear()
	var screen := PartyScreen.new().setup(db, CharacterArt.load_manifest(), party, "Dev sample stash" if stash else "")
	_root().add_child(screen)
	return screen


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## A key press and release, as the keyboard or a gamepad sends them.
func _press(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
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


static func _label(node: Node, text: String) -> Label:
	for child in node.get_children():
		if child is Label and (child as Label).text == text:
			return child
		var found := _label(child, text)
		if found != null:
			return found
	return null


static func _rows(equip: EquipScreen) -> Array:
	return equip._rows.map(func(b: Button) -> String: return str(b.get_meta("item")))


static func _row(equip: EquipScreen, item_id: String) -> Button:
	for b in equip._rows:
		if str(b.get_meta("item")) == item_id:
			return b
	return null


static func _frames(figure: MenuStyle.Figure) -> String:
	return figure.frames.resource_path.get_file() if figure.frames != null else ""


func test_roster_shows_faces_levels_vitals_and_badges() -> void:
	var screen := _mount(true, ["lincs", "imani", "pip", "lys", "odran"])
	var db := screen.db
	check_eq(screen._entries.size(), 5)
	var odran := BattleUnit.from_data(db, "odran")
	var entry := _texts(screen._entries[4])
	for phrase in ["Odran", "SPECIAL", "GUEST", "White Knight · Lv 50", "%d/%d" % [odran.max_hp, odran.max_hp], "%d/%d" % [odran.max_mp, odran.max_mp]]:
		check(phrase in entry, "Odran's entry shows " + phrase)
	var pip := _texts(screen._entries[2])
	check("Squire · Lv 1" in pip and "40/40" in pip and "8/8" in pip, pip)
	check(not "SPECIAL" in pip and not "GUEST" in pip, "an ordinary squire has no badge")
	check("SPECIAL" in _texts(screen._entries[0]) and not "GUEST" in _texts(screen._entries[0]), "the hero")
	for b in screen._entries:
		var faces := b.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is MenuStyle.Face)
		check(faces.size() == 1 and faces[0].texture != null, "every member shows a chat face")
	var header := _texts(screen._home)
	check("DEV SAMPLE STASH · not story content" in header, "the sample is marked")
	check("1 gear" in header)
	screen.free()


func test_detail_lists_stats_gear_and_only_learned_abilities() -> void:
	var screen := _mount(true, ["lincs", "imani", "pip", "lys", "odran"])
	screen._select(4)
	var abilities := _texts(screen._abilities)
	check("Verdict · 14 MP" in abilities, "Lv 40 skill learned")
	check("Bulwark" in abilities and "Shield Bash · 3 MP" in abilities, "shield skills")
	check(not "Sanctuary" in abilities, "the Lv 60 skill stays hidden until it is learned")
	var odran := screen.party.member("odran")
	var stats := screen.party.stats(screen.db, odran)
	check(str(stats.atk) in _texts(screen._stats) and str(stats.res) in _texts(screen._stats))
	check_eq(_label(screen._gear, "Dawnsworn Blade").get_theme_color("font_color"), MenuStyle.rarity_color(screen.art, "epic"), "gear in its rarity color")
	check_eq(_label(screen._gear, "Dawnsworn Helm").get_theme_color("font_color"), MenuStyle.rarity_color(screen.art, "rare"))
	check("AI-controlled" in screen._job.text)
	check_eq(_frames(screen._figure), "05-odran.tres")
	screen._select(2)
	var pip := _texts(screen._abilities)
	check("Strike" in pip and "None learned yet" in pip and not "Item" in pip, "Squires start with Strike: " + pip)
	check(screen._move_note.visible, "squires move in straight lines")
	check_eq(screen._look.text, "Level 1")
	check(not "Two Handed!" in _texts(screen._abilities))
	screen.free()


func test_party_lists_chemist_commands_as_the_job_learns_them() -> void:
	var screen := _mount(true, ["practice_chemist"])
	var m := screen.party.member("practice_chemist")
	for level in [2, 3, 5, 6]:
		m.job_level = level
		screen._select(0)
		var abilities := _texts(screen._abilities)
		check("Job Lv %d" % level in screen._job.text)
		check_eq("Command" in abilities, level >= 3)
		check_eq(_label(screen._abilities, "Item") != null, level >= 3)
		check_eq("Throw Item" in abilities, level >= 6)
		check(not "Passive" in abilities)
	screen.free()


func test_rarity_colors_come_from_the_art_manifest() -> void:
	var art := CharacterArt.load_manifest()
	check_eq(art.rarity_accent("rare"), Color("#347AE3"))
	check_eq(art.rarity_accent("Epic"), Color("#AC4CE5"))
	check_eq(art.rarity_accent("legendary"), Color("#FF982F"))
	check_eq(art.rarity_accent("common").a, 0.0, "Common has no accent")
	check_eq(MenuStyle.rarity_color(art, "common"), MenuStyle.COMMON, "readable plain text")
	var rare := MenuStyle.rarity_color(art, "rare")
	check(rare.b > rare.r and rare.get_luminance() > art.rarity_accent("rare").get_luminance(), "Rare stays blue, lifted for dark panels")
	var pips := MenuStyle.pips(art, {"rarity": "legendary"})
	check_eq(pips.count, 4, "one pip per tier above Common")
	pips.free()


func test_unavailable_actions_are_greyed_with_the_reason() -> void:
	var screen := _mount(true, ["lincs", "odran"])
	var equip := screen._actions[0]
	var change_job := screen._actions[1]
	check(not equip.disabled, "Lincs can change gear")
	check(not change_job.disabled, "Lincs can change jobs")
	screen._select(1)
	check(equip.disabled, "a guest's gear is story-locked")
	check_eq(equip.get_meta("reason"), "Odran's gear is story-locked.")
	check(change_job.disabled, "so is a guest's job")
	change_job.grab_focus()
	check_eq(screen._reason.text, "Odran's job is story-locked.", "focusing a greyed action says why")
	screen._act("equip")
	screen._act("change_job")
	check(screen._equip == null and screen._jobs == null, "no way into a guest's gear or job")
	screen.free()


func test_keys_move_through_roster_and_actions_and_back_out() -> void:
	var screen := _mount()
	check(_focus() == screen._entries[0], "opens on the first member")
	_press("ui_down")
	check(_focus() == screen._entries[1] and screen._name.text == "Imani", "down shows the next member")
	_press("ui_up")
	_press("ui_up")
	check(_focus() == screen._entries[3] and screen._index == 3, "up wraps to the last member")
	_press("ui_accept")
	check(_focus() == screen._actions[0], "Enter goes to the actions")
	_press("ui_right")
	check(_focus() == screen._actions[1])
	_press("ui_cancel")
	check(_focus() == screen._entries[3], "Esc backs out one step")
	_press("menu_next")
	check(_focus() == screen._entries[0] and screen._index == 0, "next member wraps")
	_press("ui_accept")
	_press("ui_accept")
	check(screen._equip != null and _focus() == screen._equip._slot_buttons[0], "Enter, Enter: Equip, on the weapon slot")
	_press("ui_cancel")
	check(screen._equip == null and _focus() == screen._actions[0], "Esc returns to the Equip action")
	var closed := [false]
	screen.closed.connect(func() -> void: closed[0] = true)
	_press("ui_cancel")
	_press("ui_cancel")
	check(closed[0], "Esc from the roster closes the screen")
	screen.free()


func test_gamepad_and_member_keys_are_bound() -> void:
	var pad := {JOY_BUTTON_A: "ui_accept", JOY_BUTTON_B: "ui_cancel", JOY_BUTTON_LEFT_SHOULDER: "menu_prev", JOY_BUTTON_RIGHT_SHOULDER: "menu_next"}
	for button: JoyButton in pad:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = true
		ev.device = 2  # any gamepad, not just the first
		check(InputMap.event_is_action(ev, pad[button]), pad[button])
	for key: Key in {KEY_Q: 0, KEY_E: 0, KEY_PAGEUP: 0, KEY_PAGEDOWN: 0}:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.pressed = true
		check(InputMap.event_is_action(ev, "menu_prev" if key in [KEY_Q, KEY_PAGEUP] else "menu_next"), OS.get_keycode_string(key))


func test_equip_lists_owned_items_with_rarity_and_level_locks() -> void:
	var screen := _mount()
	var equip := screen.open_equip(1)  # Imani
	check(not screen._home.visible, "Equip replaces the party page")
	check_eq(equip._slot_buttons.size(), 10)
	check_eq(_texts(equip._slot_buttons[5]).get_slice("\n", 0), "Legs", "greaves have their own slot")
	check("Practice Sword" in _texts(equip._slot_buttons[0]) and "— empty" in _texts(equip._slot_buttons[1]))
	check_eq(_rows(equip), ["", "iron_blade", "practice_sword", "dawnsworn_blade", "ash_bow", "oak_staff"], "Remove, then owned weapons, wearable first")
	var epic := _row(equip, "dawnsworn_blade")
	check(epic.disabled, "a Lv 50 blade is greyed out for a Lv 1 squire")
	check_eq(_label(epic, "Dawnsworn Blade").get_theme_color("font_color"), MenuStyle.COMMON, "grey name for a disabled item")
	check(_label(epic, "Lv 50") != null)
	epic.grab_focus()
	check("Requires Lv 50." in _texts(equip._info) and "Epic weapon · Lv 50" in _texts(equip._info), "the reason, rarity and level")
	equip._slot_buttons[1].grab_focus()
	check_eq(_rows(equip), [EquipScreen.NOTHING], "no shield in the stash")
	check(equip._rows[0].disabled)
	equip._slot_buttons[2].grab_focus()
	check_eq(_rows(equip), ["", "dawnsworn_helm"])
	screen.free()


func test_trying_an_item_shows_the_diff_then_wearing_commits() -> void:
	var screen := _mount()
	var equip := screen.open_equip(1)
	var imani := equip.member()
	equip._slot_buttons[3].grab_focus()
	_press("ui_right")
	check(_focus() == _row(equip, "chain_coat"), "into the armor list: the rarer coat first")
	var def: Array = equip._stat_cells["def"]
	check_eq([def[0].text, def[1].text, def[2].text, def[3].text], ["9", "→", "12", "+3"])
	check_eq(equip._stat_cells["spd"][3].text, "-1")
	check_eq(equip._stat_cells["atk"][3].text, "", "unchanged")
	check_eq(equip._stats_title.text, "STATS WITH CHAIN COAT")
	check_eq(imani.gear.armor, "cloth_tunic", "trying changes nothing")
	var look := screen.art.dressed(screen.db, imani.unit_id, imani.job, equip.worn_preview())
	check_eq(equip._portrait.texture.get_image().get_data(), screen.art.dressed_face(look, "neutral", "portraits").get_image().get_data(), "no stat-based reaction")
	_press("ui_accept")
	check_eq(imani.gear.armor, "chain_coat")
	check_eq(screen.party.owned("cloth_tunic"), 1, "the tunic went back to the stash")
	check(_focus() == equip._slot_buttons[3], "back on the slot")
	check_eq([def[0].text, def[2].text], ["12", ""], "the new numbers, no comparison")
	check("Chain Coat" in _texts(equip._slot_buttons[3]))
	_press("ui_cancel")
	check(screen._equip == null and screen._home.visible, "Esc on the slots returns to the party")
	check("Chain Coat" in _texts(screen._gear), "the detail shows the new gear")
	screen.free()


func test_preview_draws_the_gear_being_tried_through_character_art() -> void:
	var screen := _mount()
	var equip := screen.open_equip(0)  # Lincs
	check_eq(_frames(equip._figure), "01-lincs-level-1.tres")
	check_eq(equip._look.text, "Level 1")
	_press("ui_accept")
	_row(equip, "").grab_focus()
	check_eq(_frames(equip._figure), "01-lincs-level-1-unarmed.tres", "Remove previews the unarmed look before committing")
	check_eq(equip._look.text, "Level 1 Unarmed")
	check_eq(equip._stats_title.text, "STATS WITHOUT GRANDFATHER'S SWORD")
	_press("ui_cancel")
	check_eq(_frames(equip._figure), "01-lincs-level-1.tres", "backing out restores the worn look")
	_press("ui_accept")
	_row(equip, "iron_blade").grab_focus()
	check_eq(equip._look.text, "Squire gear")
	var preview := equip._figure.frames
	check(preview != null and preview != screen.art.walk("lincs", 2), "the generic sword is visible")
	_press("ui_accept")
	check_eq(screen.party.member("lincs").gear.weapon, "iron_blade")
	check_eq(screen.party.owned("grandfathers_sword"), 1)
	_press("ui_cancel")
	check(screen._figure.frames == preview, "the party screen draws the same look")
	screen.free()


func test_members_without_art_fall_back_cleanly() -> void:
	var screen := _mount(true, PackedStringArray(["rhen", "pip"]))
	check(screen._figure.frames == null and screen._portrait.texture == null, "no art: a silhouette and an initial")
	check_eq(screen._look.text, "No character art yet")
	check_eq(screen._portrait.initial, "R")
	var equip := screen.open_equip(0)
	_press("ui_accept")
	check(_focus() == _row(equip, "iron_blade"))
	check(equip._figure.frames == null)
	_press("ui_accept")
	check_eq(screen.party.member("rhen").gear.weapon, "iron_blade")
	screen.free()


func test_member_keys_wrap_through_the_four_squires() -> void:
	var screen := _mount()
	var equip := screen.open_equip(3)  # Lys
	check_eq(equip._switcher.text, "Q ◀   4 / 4   ▶ E", "four members whose gear can change")
	equip._slot_buttons[2].grab_focus()
	_press("menu_next")
	check_eq([equip.index, equip._name.text], [0, "Lincs"], "back to Lincs")
	check(_focus() == equip._slot_buttons[2], "stays on the same slot")
	_press("menu_prev")
	check_eq(equip.index, 3)
	_press("menu_next")
	_press("ui_cancel")
	check_eq(screen._index, 0, "the party screen shows whoever Equip ended on")
	screen.free()


func test_empty_stash() -> void:
	var screen := _mount(false)
	check(not "DEV SAMPLE" in _texts(screen._home), "no sample banner")
	check("0 gear   ·   0 supplies" in _texts(screen._home))
	var equip := screen.open_equip(1)
	check_eq(_rows(equip), [""], "only Remove for the weapon slot")
	_press("ui_accept")
	check(_focus() == equip._rows[0], "Remove is the only choice")
	equip._slot_buttons[7].grab_focus()
	check_eq(_rows(equip), [EquipScreen.NOTHING])
	check("Nothing in the stash fits this slot." in _texts(equip._items))
	screen.free()


func test_default_screen_uses_opening_party_and_its_stash() -> void:
	var screen := PartyScreen.new()
	_root().add_child(screen)
	var original := screen.party.to_dict()
	check_eq(screen._entries.size(), 4)
	check(not "Odran" in _texts(screen._home) and not "DEV SAMPLE" in _texts(screen._home))
	check_eq(screen._supplies.get_child_count(), 16)
	check("Charm-Reversal" in _texts(screen._supplies) and "×99" in _texts(screen._supplies))
	check("56 gear" in screen._stash.text and "792 supplies" in screen._stash.text)
	var equip := screen.open_equip(0)
	check_eq(_frames(equip._figure), "01-lincs-level-1.tres")
	check_eq(_rows(equip).size(), 11, "10 spare weapons plus Remove")
	_row(equip, "glory_long_sword").grab_focus()
	check("Lincs' Un-obtainable Glory" in _texts(equip._info) and "0/8 worn" in _texts(equip._info))
	check_eq(equip._look.text, "Squire gear")
	for id in ["bronze_two_handed_sword", "iron_long_sword", "steel_dagger"]:
		var button := _row(equip, id)
		button.grab_focus()
		check(button.disabled and "Requires" in _texts(equip._info))
		check_eq(equip.worn_preview(), equip.member().equipment())
		_press("ui_accept")
	equip._slot_buttons[1].grab_focus()
	check_eq(_rows(equip).size(), 3)
	for button in equip._rows:
		check(button.disabled)
	_row(equip, "bronze_square_shield").grab_focus()
	check("Squires can't wield shields." in _texts(equip._info))
	equip._slot_buttons[8].grab_focus()
	check_eq(_rows(equip).size(), 17, "16 general rings and one set piece")
	_press("ui_right")
	_press("ui_up")
	check(_focus() == equip._rows[-1], "the long list wraps")
	check_eq(screen.party.to_dict(), original, "browsing never commits equipment")
	screen.free()


func test_items_screen_filters_the_stash_and_asks_before_discarding() -> void:
	var screen := _mount()
	var items := screen.open_items()
	check_eq(items.filter, "all")
	var tabs: Array = items._tabs.values().map(func(b: Button) -> String: return b.text)
	check_eq(tabs.slice(0, 10), ["All  13", "Potions  2", "Head  1", "Necklace  0", "Chest  2", "Belt  0", "Gloves  0", "Ring  0", "Legs  1", "Boots  1"])
	check_eq(Array(items.items_in("potions")), ["healing_tonic", "fire_flask"], "a fire flask also counts as a potion")
	check("throwing_knife" in items.items_in("weapons") and not "throwing_knife" in items.items_in("potions"))
	_press("menu_next")
	check_eq([items.filter, items._item, items._action.text], ["potions", "healing_tonic", "Empty"], "E steps to the next filter")
	for phrase in ["HP +7", "Use with Item (Chemist Lv 3)", "Throw up to 4 tiles with Throw Item (Chemist Lv 6)"]:
		check(phrase in _texts(items._info), phrase)
	_press("ui_accept")
	check(items._confirm.visible, "Enter asks first")
	check_eq([items._confirm_buttons[0].text, items._confirm_buttons[1].text], ["Empty 1", "Empty all 3"])
	_press("ui_cancel")
	check(not items._confirm.visible and screen._items == items, "Esc closes the question, not the screen")
	check_eq(screen.party.owned("healing_tonic"), 3)
	_press("ui_accept")
	items._confirm_buttons[0].pressed.emit()
	check_eq(screen.party.owned("healing_tonic"), 2)
	_press("ui_accept")
	items._confirm_buttons[1].pressed.emit()
	check_eq(screen.party.owned("healing_tonic"), 0)
	check_eq([items._item, items._action.text], ["fire_flask", "Destroy"], "the next potion takes its place")
	screen.party.add_item("grandfathers_sword")
	items.show_filter("weapons")
	items._row_of("grandfathers_sword").grab_focus()
	check(items._action.disabled and "can't be discarded" in items._reason.text, "the heirloom stays")
	_press("ui_cancel")
	check(screen._items == null and _focus() == screen._actions[PartyScreen.ACTIONS.keys().find("items")], "Esc returns to the Items action")
	screen.free()
