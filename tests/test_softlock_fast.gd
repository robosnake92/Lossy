extends "res://tests/test_case.gd"
## The soft-lock search finds a trapped layout and passes the test floor.


func run() -> void:
	check(SoftlockSearch.check(FloorLoader.load_floor("floor_00_test")).is_empty(), "floor_00_test has no static problems")
	check(SoftlockSearch.check(FloorLoader.load_floor("floor_04_archive")).is_empty(), "floor_04_archive has no static problems")
	var trapped := FloorLoader.parse_dict({
		"id": "trap", "rows": ["#######", "#S.#.E#", "#######"],
		"cameras": [{"id": "cam_a", "rect": [4, 0, 2, 2], "quality": 50}],
		"junctions": [], "guards": [], "solver_route": []})
	check(not SoftlockSearch.check(trapped).is_empty(), "a walled-off exit is reported")
