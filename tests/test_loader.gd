extends "res://tests/test_case.gd"
## FloorLoader accepts the test floor and rejects malformed ones.


func run() -> void:
	var def := FloorLoader.load_floor("floor_00_test")
	check_eq(def.errors, PackedStringArray(), "floor_00_test loads without errors")
	check_eq(def.width, 16, "width")
	check_eq(def.height, 10, "height")
	check_eq(def.cameras.size(), 1, "one camera")
	check_eq(def.junctions.size(), 1, "one junction")
	check_eq(def.guards.size(), 1, "one guard")
	var grid := FloorGrid.from_def(def)
	check_eq(grid.spawn_tile, Vector2i(1, 1), "spawn tile")
	check_eq(grid.exit_tile, Vector2i(14, 1), "exit tile")
	var used := {}
	for y in def.height:
		for x in def.width:
			used[grid.surface_at(x, y)] = true
	check_eq(used.size(), Surfaces.IDS.size(), "the test floor shows every surface")

	check_eq(FloorLoader.load_floor("no_such_floor").errors.size(), 1, "missing file is one error")

	_expect_error(func(d: Dictionary) -> void: d["rows"][1] = d["rows"][1].replace("S", "."), "exactly one S", "missing S")
	_expect_error(func(d: Dictionary) -> void: d["rows"][1] = d["rows"][1].replace("E", "."), "exactly one E", "missing E")
	_expect_error(func(d: Dictionary) -> void: d["junctions"] = [], "has no junctions entry", "J without entry")
	_expect_error(func(d: Dictionary) -> void: d["junctions"][0]["tile"] = [3, 4], "is not a J", "entry off its J")
	_expect_error(func(d: Dictionary) -> void: d["cameras"][0]["rect"] = [10.5, 2, 8, 6], "past the floor bounds", "rect out of bounds")
	_expect_error(func(d: Dictionary) -> void: d["cameras"][0]["rect"] = [4.5, 2, 7, 6], "even number", "odd rect width")
	_expect_error(func(d: Dictionary) -> void: d["cameras"][0]["rect"] = [4.25, 2, 8, 6], "multiple of 0.5", "rect off the snap grid")
	_expect_error(func(d: Dictionary) -> void: d["cameras"][0]["rect"] = [0, 0, 4, 4], "spawn is inside", "spawn in camera")
	_expect_error(func(d: Dictionary) -> void: d["cameras"] = [], "1-3 cameras", "no cameras")
	_expect_error(func(d: Dictionary) -> void: d["rows"][0] = "#" + ".".repeat(14) + "#", "border tile", "open border")
	_expect_error(func(d: Dictionary) -> void: d["rows"][2] = d["rows"][2] + "#", "has length", "ragged row")
	_expect_error(func(d: Dictionary) -> void: d["rows"][1] = d["rows"][1].replace("....", "..?."), "unknown tile", "unknown glyph")
	_expect_error(func(d: Dictionary) -> void: d["guards"][0]["waypoints"][0] = [0, 0], "not walkable", "guard waypoint in a wall")
	_expect_error(func(d: Dictionary) -> void:
		for y in range(1, 9):
			d["rows"][y] = d["rows"][y].substr(0, 3) + "#" + d["rows"][y].substr(4),
		"exit is not reachable", "walled-off exit")

	var text_def := FloorLoader.parse_text("not json")
	check(text_def.errors.size() > 0, "garbage text is an error")


func _expect_error(mutate: Callable, fragment: String, label: String) -> void:
	var text := FileAccess.get_file_as_string("res://data/floors/floor_00_test.json")
	var data: Dictionary = JSON.parse_string(text)
	mutate.call(data)
	var def := FloorLoader.parse_dict(data)
	var found := false
	for error in def.errors:
		if error.contains(fragment):
			found = true
	check(found, "%s: expected an error containing '%s', got %s" % [label, fragment, def.errors])
