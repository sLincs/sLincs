extends TestCase

const TERRAIN := {"g": {"move_cost": 1, "walkable": true}, "w": {"move_cost": 2, "walkable": true}, "x": {"walkable": false}}


func test_flat_range_is_a_diamond() -> void:
	var m := make_map(["00000", "00000", "00000", "00000", "00000"])
	var reach := Pathfinder.reachable(m, TERRAIN, Vector2i(2, 2), 2, 1)
	check_eq(reach.size(), 13, "cells within 2 steps")


func test_jump_limits_climbing() -> void:
	var m := make_map(["030", "030", "030"])
	check(not Pathfinder.reachable(m, TERRAIN, Vector2i(0, 1), 4, 2).has(Vector2i(2, 1)), "wall of 3 blocks jump 2")
	check(Pathfinder.reachable(m, TERRAIN, Vector2i(0, 1), 4, 3).has(Vector2i(2, 1)), "jump 3 climbs over")


func test_terrain_cost_and_walls() -> void:
	var m := make_map(["000", "000"], ["gwg", "gxg"])
	var reach := Pathfinder.reachable(m, TERRAIN, Vector2i(0, 0), 2, 1)
	check(reach.has(Vector2i(1, 0)), "water costs 2, reachable with 2 move")
	check(not reach.has(Vector2i(2, 0)), "beyond water needs 3 move")
	check(not reach.has(Vector2i(1, 1)), "rock is never walkable")


func test_blocked_cells_and_path() -> void:
	var m := make_map(["000", "000", "000"])
	var blocked := {Vector2i(1, 0): true, Vector2i(1, 1): true}
	var reach := Pathfinder.reachable(m, TERRAIN, Vector2i(0, 0), 10, 1, blocked)
	var path := Pathfinder.path_to(reach, Vector2i(2, 0))
	check_eq(path.size(), 7, "detour around blocked column")
	check_eq(path[0], Vector2i(0, 0))
	check_eq(path[path.size() - 1], Vector2i(2, 0))
	check(Pathfinder.path_to(reach, Vector2i(1, 0)).is_empty(), "blocked cell has no path")
