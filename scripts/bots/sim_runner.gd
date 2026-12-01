class_name SimRunner
extends RefCounted
## Runs a FloorSim headless with a bot until an outcome or a time limit.


## Returns {outcome, time, peak_alarm, alerts, route_finished}.
static func run_solver(def: FloorDef, balance: Balance, max_seconds: float) -> Dictionary:
	var sim := FloorSim.new(def, balance)
	var bot := SolverBot.new(def.solver_route)
	var alerts := 0
	var limit := roundi(max_seconds * 60.0)
	while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < limit:
		for event in sim.step(bot.next_input(sim)):
			if event.type == SimEvent.Type.ALERT:
				alerts += 1
	return {
		"outcome": sim.outcome,
		"time": sim.time_seconds(),
		"peak_alarm": sim.peak_alarm,
		"alerts": alerts,
		"route_finished": bot.finished(),
	}
