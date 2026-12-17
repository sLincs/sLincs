extends TestCase
## The facing choices stay in map order while the camera rotates.


func _mount() -> BattleHud:
	var hud := BattleHud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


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
