extends TestCase

const Preview := preload("res://addons/tactics_tools/squire_preview.gd")


func test_walks_and_controls() -> void:
	var panel := Preview.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(panel)
	check_eq(panel._units.size(), 6)
	check_eq(panel._angles.size(), 8)
	for unit in panel._units.size():
		panel._select(unit)
		var frames: Array = panel._party[unit].frames
		check_eq(panel._gear_bar.visible, frames.size() > 1)
		check_eq(panel._gear_bar.get_child_count(), frames.size(), "one button per outfit")
		check(panel._units[unit].icon != null, "every character has a face")
		for gear in frames.size():
			panel._equip(gear)
			check(panel._sprite.is_playing(), "changing outfit keeps playback running")
			var clips := panel._sprite.sprite_frames
			check_eq(clips.resource_path.get_file(), frames[gear])
			for i in Preview.DIRECTIONS.size():
				var direction: String = Preview.DIRECTIONS[i]
				check_eq(clips.get_frame_count(direction), 4, direction)
				check(clips.get_animation_loop(direction), "walk loops")
				var stride_a := clips.get_frame_texture(direction, 1) as AtlasTexture
				var stride_b := clips.get_frame_texture(direction, 3) as AtlasTexture
				check_eq(stride_a.region, Rect2(160 * i, 224, 160, 224), direction)
				check_eq(stride_b.region, Rect2(160 * i, 448, 160, 224), direction)
				check_eq(stride_a.atlas.get_size(), Vector2(1280, 672))
	panel._select(0)
	panel._equip(2)
	check_eq(panel._sprite.sprite_frames.resource_path.get_file(), "01-lincs-level-1-unarmed.tres")
	panel._select(1)
	check_eq(panel._sprite.sprite_frames.resource_path.get_file(), "02-imani-level-1.tres", "fewer outfits: the last one")
	panel._select(0)
	panel._face(7, true)
	check(not panel._turn.button_pressed, "a manual angle stops auto-turn")
	check_eq(panel._sprite.animation, &"SW")
	panel._turn.button_pressed = true
	for i in 3:
		panel._on_loop()
	check_eq(panel._sprite.animation, &"S", "auto-turn wraps")
	panel._step()
	check_eq(panel._sprite.frame, 1)
	panel._equip(0)
	check(not panel._sprite.is_playing(), "gear change respects pause")
	panel._toggle_pause()
	panel.hide()
	check(not panel._sprite.is_playing(), "hidden tab sleeps")
	panel.show()
	check(panel._sprite.is_playing(), "returns to playback")
	panel.free()
