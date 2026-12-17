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


func test_line_movement_goes_straight_only() -> void:
	var m := make_map(["00000", "00000", "00000", "00000", "00000"])
	var reach := Pathfinder.reachable_line(m, TERRAIN, Vector2i(2, 2), 2, 1)
	check_eq(reach.size(), 9, "start + 2 tiles in each of 4 directions")
	check(not reach.has(Vector2i(3, 3)), "no turning corners")
	check_eq(Pathfinder.path_to(reach, Vector2i(2, 0)), [Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 0)])


func test_line_movement_stops_at_obstacles() -> void:
	var m := make_map(["00200", "00000", "00000"], ["ggggg", "gggxg", "gwggg"])
	var reach := Pathfinder.reachable_line(m, TERRAIN, Vector2i(2, 1), 2, 1, {Vector2i(1, 1): true})
	check(not reach.has(Vector2i(2, 0)), "a 2-step rise stops jump 1")
	check(not reach.has(Vector2i(3, 1)), "rock stops the line")
	check(not reach.has(Vector2i(0, 1)), "can't pass a blocked cell")
	check(reach.has(Vector2i(2, 2)), "one step down is fine")
	check(Pathfinder.reachable_line(m, TERRAIN, Vector2i(2, 1), 2, 2).has(Vector2i(2, 0)), "jump 2 climbs it")
	var water := Pathfinder.reachable_line(m, TERRAIN, Vector2i(0, 2), 2, 1)
	check(water.has(Vector2i(1, 2)) and not water.has(Vector2i(2, 2)), "shallows cost 2 of the 2 move points")


func test_missing_cells_block_paths_and_count_as_map_edges() -> void:
	var st := make_state(["000", "000", "000"], ["g.g", "ggg", "ggg"])
	var gap := Vector2i(1, 0)
	var gob := place(st, "goblin", Vector2i(1, 1))
	check(st.map.is_edge(gob.cell) and not st.map.is_edge(gap))
	check_eq(st.flee_path(gob), [gob.cell])
	check(st.arrive("odran", gap) == null)
	check(not st.full_reach(gob).has(gap))
	check(not st.cells_in_range(gob.cell, st.ability(gob.attack)).has(gap))
	var terrain := st.db.table("terrain")
	check(Pathfinder.reachable(st.map, terrain, gap, 5, 2).is_empty())
	check(Pathfinder.reachable_line(st.map, terrain, gap, 5, 2).is_empty())
	check(not Pathfinder.reachable(st.map, terrain, Vector2i.ZERO, 2, 2).has(Vector2i(2, 0)))
