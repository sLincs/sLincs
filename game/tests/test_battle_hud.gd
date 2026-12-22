extends TestCase
## Battle HUD presentation and controls.

const Model := preload("res://src/battle/models/battle_model.gd")


func _mount() -> BattleHud:
	var hud := BattleHud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func test_dialog_portrait_follows_reveal_speed_punctuation_and_skip() -> void:
	var hud := _mount()
	var db := GameData.load_all()
	var unit := BattleUnit.from_data(db, "pip")
	var parts := Model.outfit(db, CharacterArt.load_manifest(), unit, {})
	var face := hud._dialog_face
	var settings := GameSettings.new()
	for speed: String in ["Slow", "Normal", "Fast"]:
		settings.options.text = speed
		hud.configure(settings)
		hud.show_dialog("Pip", "Wait, what?", Color.WHITE, parts)
		var rate: float = {"Slow": 24.0, "Normal": 45.0, "Fast": 80.0}[speed]
		hud._reveal.custom_step(2.5 / rate)
		check_eq(face._cursor, hud._dialog_text.visible_characters)
		check_eq(face._cursor, 2)
		check(face._target != Vector3.ZERO)
		hud._reveal.custom_step(3.0 / rate)
		check_eq(face._target, Vector3.ZERO, "comma")
		hud._reveal.custom_step(2.0 / rate)
		check(face._target.x < 0, "lift on question")
		hud.advance_dialog()
		check_eq(face._target, Vector3.ZERO, "skip stops speaking")
		check_eq(hud._dialog_text.visible_ratio, 1.0)
		check(hud.is_dialog_open(), "first press only reveals the line")
		hud.hide_dialog()
	hud.free()


func test_camera_rotation_changes_arrows_and_preserves_facing_choices() -> void:
	var hud := _mount()
	hud.set_north(5)  # true north points up and left
	hud.show_facing()
	var buttons := hud._commands.get_children()
	check_eq(buttons.size(), 4)
	check("↑ NE" in hud._compass.text)
	for i in 4:
		check(buttons[i].text.begins_with(["↖", "↗", "↘", "↙"][i]))
	hud.set_north(3)
	check("↑ NW" in hud._compass.text)
	var picked := PackedStringArray()
	hud.command_chosen.connect(func(id: String) -> void: picked.append(id))
	for i in 4:
		check(buttons[i].text.begins_with(["↗", "↘", "↙", "↖"][i]))
		buttons[i].pressed.emit()
	check_eq(picked, PackedStringArray(["north", "east", "south", "west"]))
	hud.free()


func test_forecast_explains_rear_attack_chances() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i.ZERO)
	var gob := place(st, "goblin", Vector2i.RIGHT)
	gob.facing = Vector2i.RIGHT
	var hud := _mount()
	hud.show_forecast(pip, gob, "Strike", st.forecast(pip, gob, pip.attack))
	var forecast := hud._forecast.get_parsed_text()
	for phrase in ["From the back", "Hit 85%", "Miss 5%", "Dodge 5%", "Block 5%"]:
		check(phrase in forecast, "missing %s" % phrase)
	check(not "Resist" in forecast)
	hud.free()


func test_flight_shows_range_once_without_repeating_the_class() -> void:
	var hud := _mount()
	var db := GameData.load_all()
	hud.set_actor(BattleUnit.from_data(db, "big_parrot"), db)
	var text := hud._unit_text.get_parsed_text()
	check_eq(text.count("Big Parrot"), 1)
	check("Fly 8" in text and not "Jump" in text)
	hud.set_actor(BattleUnit.from_data(db, "lincs"), db)
	text = hud._unit_text.get_parsed_text()
	check("Lincs" in text and "Squire" in text and "Jump" in text)
	hud.free()


func test_revival_forecast_warns_of_damage_to_an_undead_ally() -> void:
	var st := make_state(["00"])
	var knight := place(st, "odran", Vector2i.ZERO)
	var ally := place(st, "lys", Vector2i.RIGHT)
	ally.undead = true
	ally.hp = 20
	var hud := _mount()
	hud.show_forecast(knight, ally, "Second Dawn", st.forecast(knight, ally, "second_dawn"))
	var forecast := hud._forecast.get_parsed_text()
	for phrase in ["Damage 20", "KO 100%", "Friendly fire!", "undead"]:
		check(phrase in forecast, "missing %s in %s" % [phrase, forecast])
	ally.knock_out()
	ally.ko_turns = 0
	hud.set_actor(ally, st.db)
	check("Cannot be revived" in hud._unit_text.get_parsed_text())
	ally.undead = false
	hud.set_actor(ally, st.db)
	check("Last chance to revive" in hud._unit_text.get_parsed_text())
	hud.free()


func test_only_the_public_objective_appears_during_the_ambush() -> void:
	var def := BattleState.load_battle("res://battles/opening_ambush.json")
	var st := BattleState.from_battle(GameData.load_all(), def)
	var hud := _mount()
	hud.set_objective(st.objective)
	hud.set_timeline(st.timeline())
	check(hud._objective.is_visible_in_tree())
	check_eq(hud._objective.get_parsed_text(), "Victory condition\nDefeat all Enemies")
	hud.end_combat()
	check(not hud._objective.is_visible_in_tree())
	check(not hud._timeline.is_visible_in_tree(), "no turns after combat")
	hud.free()


func test_forecast_shows_monk_odds_and_taunt_without_a_false_damage_line() -> void:
	var st := make_state(["00"])
	var actor := place(st, "pip", Vector2i.ZERO)
	var target := place(st, "lys", Vector2i.RIGHT)
	var hud := _mount()
	hud.show_forecast(actor, target, "Mending Palm", st.forecast(actor, target, "palm_mend"))
	check("80%" in hud._forecast.get_parsed_text())
	target.team = "enemy"
	hud.show_forecast(actor, target, "Taunt", st.forecast(actor, target, "taunt"))
	var text := hud._forecast.get_parsed_text()
	check("Taunt 80%" in text and not "Damage 0" in text and not "Hit 100%" in text, text)
	hud.free()


func test_dialog_has_medium_text_and_the_only_shadows_on_the_hud() -> void:
	var hud := _mount()
	hud.show_dialog("Lincs", "Ready.", Color.WHITE)
	check_eq(hud._dialog_name.get_theme_font_size("font_size"), 36)
	check_eq(hud._dialog_name.get_theme_font("font"), GameFonts.name_font())
	check_eq(hud._dialog_text.get_theme_font_size("font_size"), 24)
	check_eq(hud._dialog_text.get_theme_font("font"), GameFonts.name_font())
	for label: Label in [hud._dialog_name, hud._dialog_text, hud._dialog_hint, hud._dialog_badge]:
		check(label.get_theme_color("font_shadow_color").a > 0)
	for label: Control in [hud._message, hud._result_title, hud._unit_text, hud._forecast]:
		check_eq(label.get_theme_color("font_shadow_color").a, 0.0)
	hud.free()
