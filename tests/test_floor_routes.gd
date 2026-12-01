extends "res://tests/test_case.gd"
## Every floor's authored solver route clears it in the real sim; the straight-line bot
## loses on floors 2-8; floor 5 cannot be finished without its sabotage. One line per
## floor goes to the log.

## Solver time window in seconds per floor.
const WINDOWS := {
	"floor_01_lobby": [10.0, 90.0], "floor_02_corridor": [20.0, 120.0],
	"floor_03_mosaic": [25.0, 120.0], "floor_04_archive": [30.0, 150.0],
	"floor_05_server": [30.0, 150.0], "floor_06_twin_feeds": [30.0, 150.0],
	"floor_07_vault": [40.0, 170.0], "floor_08_uplink": [40.0, 180.0],
}
const PEAK_LIMIT := 90.0
const STRAIGHT_LIMIT := 120.0


func run() -> void:
	var balance := Balance.new()
	for floor_id in GameFlow.FLOOR_ORDER:
		var def := FloorLoader.load_floor(floor_id)
		var solver := SimRunner.run_solver(def, balance, 300.0)
		var straight := SimRunner.run_straight(def, balance, STRAIGHT_LIMIT)
		print("%s solver %s t=%.1f peak=%.0f | straight %s t=%.1f peak=%.0f" % [floor_id,
				_name(solver.outcome), solver.time, solver.peak_alarm,
				_name(straight.outcome), straight.time, straight.peak_alarm])
		check_eq(solver.outcome, FloorSim.Outcome.CLEARED, "%s solver route clears the floor" % floor_id)
		var window: Array = WINDOWS[floor_id]
		check(solver.time >= window[0] and solver.time <= window[1],
				"%s solver time %.1f s is inside %s" % [floor_id, solver.time, window])
		check(solver.peak_alarm < PEAK_LIMIT, "%s solver peak alarm %.0f stays under %d" % [floor_id, solver.peak_alarm, PEAK_LIMIT])
		if floor_id != "floor_01_lobby":
			check(straight.outcome == FloorSim.Outcome.FAILED_ALARM or straight.outcome == FloorSim.Outcome.FAILED_CAUGHT,
					"%s straight-line bot loses" % floor_id)
	_check_sabotage_needed(balance)
	_check_twin_feeds_overlap(balance)


func _name(outcome: int) -> String:
	return FloorSim.Outcome.keys()[outcome]


## Floor 5 with each sabotage step replaced by an equal wait must not be finishable.
func _check_sabotage_needed(balance: Balance) -> void:
	var def := FloorLoader.load_floor("floor_05_server")
	var route: Array[Dictionary] = []
	for step in def.solver_route:
		route.append({"op": "wait", "s": balance.sabotage_time} if step["op"] == "sabotage" else step)
	def.solver_route = route
	var report := SimRunner.run_solver(def, balance, 200.0)
	check(report.outcome == FloorSim.Outcome.FAILED_ALARM or report.outcome == FloorSim.Outcome.FAILED_CAUGHT,
			"floor 5 without sabotage fails (got %s)" % _name(report.outcome))


## Twin Feeds: the solver passes at least one tile inside both camera rectangles.
func _check_twin_feeds_overlap(balance: Balance) -> void:
	var def := FloorLoader.load_floor("floor_06_twin_feeds")
	var sim := FloorSim.new(def, balance)
	var bot := SolverBot.new(def.solver_route)
	var both := false
	while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < 60 * 120:
		sim.step(bot.next_input(sim))
		var tile := Rect2(sim.pos / FloorGrid.TILE - Vector2(0.5, 0.5), Vector2.ONE)
		if def.cameras[0].rect.encloses(tile) and def.cameras[1].rect.encloses(tile):
			both = true
	check(both, "the floor 6 route passes through a tile inside both camera rectangles")
