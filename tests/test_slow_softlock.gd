extends "res://tests/test_case.gd"
## Soft-lock search on every floor: the static state search and 200 random-walk sims.


func run() -> void:
	var balance := Balance.new()
	for floor_id in GameFlow.FLOOR_ORDER:
		var def := FloorLoader.load_floor(floor_id)
		var problems := SoftlockSearch.check(def)
		for problem in problems:
			check(false, problem)
		check(problems.is_empty(), "%s static search finds no soft-lock" % floor_id)
		var dynamic := SoftlockSearch.dynamic_check(def, balance)
		for problem in dynamic:
			check(false, problem)
		check(dynamic.is_empty(), "%s random walks stay valid" % floor_id)
		print("%s softlock: static %d problems, %d walks" % [floor_id, problems.size(), SoftlockSearch.WALK_COUNT])
