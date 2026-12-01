class_name SimRunner
extends RefCounted
## Runs a FloorSim headless with a bot until an outcome or a time limit.


## Runs the named bot ("solver" or "straight") on a floor by id.
static func run(floor_id: String, bot_name: String, max_seconds: float, balance: Balance = null) -> Dictionary:
	var def := FloorLoader.load_floor(floor_id)
	var used := balance if balance != null else Balance.new()
	if bot_name == "straight":
		return run_straight(def, used, max_seconds)
	return run_solver(def, used, max_seconds)


## Returns {outcome, time, peak_alarm, alerts, route_finished}.
static func run_solver(def: FloorDef, balance: Balance, max_seconds: float) -> Dictionary:
	var sim := FloorSim.new(def, balance)
	var bot := SolverBot.new(def.solver_route)
	return _run(sim, bot.next_input, bot.finished, max_seconds)


## Runs the straight-line bot; same report as `run_solver`.
static func run_straight(def: FloorDef, balance: Balance, max_seconds: float) -> Dictionary:
	var sim := FloorSim.new(def, balance)
	var bot := StraightBot.new(sim.grid)
	return _run(sim, bot.next_input, func() -> bool: return false, max_seconds)


static func _run(sim: FloorSim, next_input: Callable, finished: Callable, max_seconds: float) -> Dictionary:
	var alerts := 0
	var limit := roundi(max_seconds * 60.0)
	while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < limit:
		for event in sim.step(next_input.call(sim)):
			if event.type == SimEvent.Type.ALERT:
				alerts += 1
	return {
		"outcome": sim.outcome,
		"time": sim.time_seconds(),
		"peak_alarm": sim.peak_alarm,
		"alerts": alerts,
		"route_finished": finished.call(),
	}
