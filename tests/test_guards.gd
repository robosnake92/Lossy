extends "res://tests/test_case.gd"
## Guards: patrol period, alert response and investigation, catching.

const ROWS: Array = [
	"####################",
	"#S.................#",
	"#..................#",
	"#..................#",
	"#..................#",
	"#..................#",
	"#..................#",
	"#.........L........#",
	"####################",
]
const WAYPOINTS: Array = [[2, 2], [16, 2], [16, 6], [2, 6]]
const FAR_CORNER := Vector2(40.0, 40.0)


func run() -> void:
	_check_patrol_period()
	_check_nearest_guard_responds()
	_check_investigate_and_resume()
	_check_catch_and_hidden()


func _def(guards: Array, camera_rect: Array = [10, 1, 6, 4]) -> FloorDef:
	var data := {
		"id": "t",
		"rows": ROWS,
		"cameras": [{"id": "cam_a", "rect": camera_rect, "quality": 45}],
		"guards": guards,
	}
	return FloorLoader.parse_dict(data)


func _check_patrol_period() -> void:
	var sim := FloorSim.new(_def([{"id": "guard_1", "waypoints": WAYPOINTS}]), Balance.new())
	var guard := sim.guards[0]
	var start := guard.pos
	var period_ticks := roundi(guard.patrol_period() * 60.0)
	var input := SimInput.new()
	var midway := false
	for i in period_ticks:
		sim.step(input)
		if i == period_ticks / 2:
			midway = guard.pos.distance_to(start) > 64.0
	var tolerance := sim.balance.guard_speed / 60.0
	check(midway, "the guard is away from its start halfway round the loop")
	check(guard.pos.distance_to(start) <= tolerance, "the guard is back at its start after one period (off by %s px)" % guard.pos.distance_to(start))
	check_near(guard.loop_length, 2.0 * (14 + 4) * 32.0, 0.01, "loop length matches the waypoint rectangle")
	check_eq(guard.mode, GuardSim.Mode.PATROL, "an undisturbed guard stays on patrol")


func _two_guard_sim() -> FloorSim:
	var guards := [
		{"id": "guard_1", "waypoints": [[2, 2], [4, 2]]},
		{"id": "guard_2", "waypoints": [[17, 5], [15, 5]]},
	]
	return FloorSim.new(_def(guards), Balance.new())


func _check_nearest_guard_responds() -> void:
	var sim := _two_guard_sim()
	sim.pos = Vector2(13.5 * 32.0, 3.5 * 32.0)
	var responder := ""
	var input := SimInput.new()
	for i in 90:
		for event in sim.step(input):
			if event.type == SimEvent.Type.GUARD_RESPOND:
				responder = event.guard_id
	check_eq(responder, "guard_2", "the guard with the shorter tile path responds")
	check_eq(sim.guards[0].mode, GuardSim.Mode.PATROL, "the farther guard keeps patrolling")
	check(sim.guards[1].is_responding(), "the responding guard is flagged as responding")


func _check_investigate_and_resume() -> void:
	var balance := Balance.new()
	var sim := FloorSim.new(_def([{"id": "guard_1", "waypoints": WAYPOINTS}]), balance)
	var guard := sim.guards[0]
	var target := Vector2i(10, 4)
	check(guard.respond_to(target), "a reachable target is accepted")
	var arrived := -1
	var left := -1
	for i in 3000:
		guard.step()
		if arrived < 0 and guard.mode == GuardSim.Mode.INVESTIGATE:
			arrived = i
		if arrived >= 0 and left < 0 and guard.mode != GuardSim.Mode.INVESTIGATE:
			left = i
		if guard.mode == GuardSim.Mode.PATROL and left >= 0:
			break
	check(arrived >= 0, "the guard reaches the alert tile")
	check(absi((left - arrived) - 180) <= 1, "the guard waits 3.0 s (waited %d ticks)" % (left - arrived))
	check_eq(guard.mode, GuardSim.Mode.PATROL, "the guard resumes patrol after investigating")
	check(guard.pos.distance_to(FloorGrid.tile_center(target)) > 1.0, "the guard walked back off the alert tile")
	check(not guard.respond_to(Vector2i(0, 0)), "an unreachable target is refused")


func _check_catch_and_hidden() -> void:
	var sim := FloorSim.new(_def([{"id": "guard_1", "waypoints": WAYPOINTS}]), Balance.new())
	sim.pos = sim.guards[0].pos + Vector2(8.0, 0.0)
	var events := sim.step(SimInput.new())
	check_eq(sim.outcome, FloorSim.Outcome.FAILED_CAUGHT, "overlapping a guard fails the floor")
	var reason := ""
	for event in events:
		if event.type == SimEvent.Type.FAILED:
			reason = event.reason
	check_eq(reason, "caught", "the failure reason is 'caught'")

	var hidden_sim := FloorSim.new(_def([{"id": "guard_1", "waypoints": WAYPOINTS}]), Balance.new())
	hidden_sim.hidden = true
	hidden_sim.pos = hidden_sim.guards[0].pos
	hidden_sim.step(SimInput.new())
	check_eq(hidden_sim.outcome, FloorSim.Outcome.RUNNING, "a hidden player is not caught")

	var near_miss := FloorSim.new(_def([{"id": "guard_1", "waypoints": WAYPOINTS}]), Balance.new())
	near_miss.pos = near_miss.guards[0].pos + Vector2(26.0, 0.0)
	near_miss.step(SimInput.new())
	check_eq(near_miss.outcome, FloorSim.Outcome.RUNNING, "bodies that only just clear each other are not a catch")
