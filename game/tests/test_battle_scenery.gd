extends TestCase
## The lighted plane follows the camera and the worn outfit without touching grid state.

const Battle := preload("res://src/battle/battle.gd")


class Defaults extends GameSettings:
	func read(_path: String = PATH) -> bool:
		return false


func test_light_follows_walk_sheet_through_camera_turns_and_gear_changes() -> void:
	var battle := Battle.new()
	battle.settings = Defaults.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(battle)
	battle.settings.options.camera = "Instant"
	var unit := battle.state.find_unit("lincs")
	var facing := unit.facing
	var sprite := battle._sprite_of(unit)
	var material := sprite.material_override as ShaderMaterial
	var sheet: Texture2D = material.get_shader_parameter("sheet")
	check_eq(sheet, sprite.sprite_frames.get_frame_texture(&"S", 0).atlas)
	for i in 4:
		battle._rotate_camera(1)
		battle._process(0.0)
		check(sprite.global_basis.x.is_equal_approx(battle.camera.global_basis.x))
		check(sprite.global_basis.y.normalized().is_equal_approx(Vector3.UP))
		check_eq(sprite.global_position, MapBuilder.cell_to_world(battle.map, unit.cell))
		check_eq(unit.facing, facing)
	unit.equipment.remove_at(unit.equipment.find("grandfathers_sword"))
	battle._refresh_unit(unit)
	var unarmed: Texture2D = material.get_shader_parameter("sheet")
	check(unarmed != sheet, "the stolen sword disappears in the lit material too")
	check_eq(unarmed, sprite.sprite_frames.get_frame_texture(sprite.animation, 0).atlas)
	unit.knock_out()
	battle._refresh_unit(unit)
	check(sprite.global_basis.y.is_equal_approx(battle.camera.global_basis.x))
	unit.revive(1)
	battle._refresh_unit(unit)
	check(sprite.global_basis.y.normalized().is_equal_approx(Vector3.UP))
	battle.free()
