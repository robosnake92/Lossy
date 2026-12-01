extends "res://tests/test_case.gd"
## Bot playthroughs of every floor: the solver clears inside the time window with the alarm
## under the limit, the straight-line bot loses on floors 2-8, floor 5 needs its sabotage,
## and a repeated solver run on the last floor is identical. One line per floor and bot
## goes to the log.

const WINDOWS := {
	"floor_01_lobby": [10.0, 90.0], "floor_02_corridor": [20.0, 120.0],
	"floor_03_mosaic": [25.0, 120.0], "floor_04_archive": [30.0, 150.0],
	"floor_05_server": [30.0, 150.0], "floor_06_twin_feeds": [30.0, 150.0],
	"floor_07_vault": [40.0, 170.0], "floor_08_uplink": [40.0, 180.0],
}
const PEAK_LIMIT := 90.0
const STRAIGHT_LIMIT := 120.0


func run() -> void:
	var total := 0.0
	for floor_id in GameFlow.FLOOR_ORDER:
		var solver := SimRunner.run(floor_id, "solver", 300.0)
		var straight := SimRunner.run(floor_id, "straight", STRAIGHT_LIMIT)
		print("%s solver %s t=%.1f peak=%.0f" % [floor_id, _name(solver.outcome), solver.time, solver.peak_alarm])
		print("%s straight %s t=%.1f peak=%.0f" % [floor_id, _name(straight.outcome), straight.time, straight.peak_alarm])
		check_eq(solver.outcome, FloorSim.Outcome.CLEARED, "%s solver clears" % floor_id)
		total += solver.time
		var window: Array = WINDOWS[floor_id]
		check(solver.time >= window[0] and solver.time <= window[1], "%s solver time %.1f is inside %s" % [floor_id, solver.time, window])
		check(solver.peak_alarm < PEAK_LIMIT, "%s solver peak alarm %.0f is under %d" % [floor_id, solver.peak_alarm, PEAK_LIMIT])
		if floor_id != "floor_01_lobby":
			check(straight.outcome == FloorSim.Outcome.FAILED_ALARM or straight.outcome == FloorSim.Outcome.FAILED_CAUGHT,
					"%s straight-line bot loses" % floor_id)
	print("solver total %.1f s" % total)
	_check_sabotage_needed()
	var first := SimRunner.run("floor_08_uplink", "solver", 300.0)
	var second := SimRunner.run("floor_08_uplink", "solver", 300.0)
	check_eq(first.time, second.time, "floor 8 solver time repeats")
	check_eq(first.peak_alarm, second.peak_alarm, "floor 8 solver peak alarm repeats")


func _name(outcome: int) -> String:
	return FloorSim.Outcome.keys()[outcome]


func _check_sabotage_needed() -> void:
	var balance := Balance.new()
	var def := FloorLoader.load_floor("floor_05_server")
	var route: Array[Dictionary] = []
	for step in def.solver_route:
		if step["op"] != "sabotage":
			route.append(step)
	def.solver_route = route
	var report := SimRunner.run_solver(def, balance, 200.0)
	check(report.outcome == FloorSim.Outcome.FAILED_ALARM or report.outcome == FloorSim.Outcome.FAILED_CAUGHT,
			"floor 5 with its sabotage steps removed fails (got %s)" % _name(report.outcome))
