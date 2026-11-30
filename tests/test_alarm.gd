extends "res://tests/test_case.gd"
## Detection ticks, the alarm and alerts, driven through FloorSim.

const ROWS: Array = [
	"##############",
	"#S...........#",
	"#............#",
	"#............#",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]
const SEEN_POS := Vector2(100.0, 100.0)
const AWAY_POS := Vector2(370.0, 200.0)


func run() -> void:
	_check_single_camera_fails()
	_check_two_cameras_fail_faster()
	_check_hold_and_drain()
	_check_alerts()
	_check_hidden_player_unseen()


func _make_sim(camera_count: int) -> FloorSim:
	var cameras: Array = []
	for i in camera_count:
		cameras.append({"id": "cam_%s" % "abc"[i], "rect": [1, 1, 4, 4], "quality": 45})
	return FloorSim.new(FloorLoader.parse_dict({"id": "t", "rows": ROWS, "cameras": cameras}), Balance.new())


func _run_until_outcome(sim: FloorSim, limit_ticks: int) -> int:
	var input := SimInput.new()
	while sim.tick < limit_ticks and sim.outcome == FloorSim.Outcome.RUNNING:
		sim.step(input)
	return sim.tick


func _check_single_camera_fails() -> void:
	var sim := _make_sim(1)
	sim.pos = SEEN_POS
	var ticks := _run_until_outcome(sim, 600)
	check_eq(sim.outcome, FloorSim.Outcome.FAILED_ALARM, "one camera seeing continuously fails the floor")
	check_near(ticks / 60.0, 5.0, 0.1, "failure at 5.0 s")


func _check_two_cameras_fail_faster() -> void:
	var sim := _make_sim(2)
	sim.pos = SEEN_POS
	var ticks := _run_until_outcome(sim, 600)
	check_eq(sim.outcome, FloorSim.Outcome.FAILED_ALARM, "two cameras fail the floor")
	check_near(ticks / 60.0, 2.5, 0.1, "failure at 2.5 s")


func _check_hold_and_drain() -> void:
	var sim := _make_sim(1)
	sim.pos = SEEN_POS
	var input := SimInput.new()
	for i in 120:
		sim.step(input)
	check_near(sim.alarm, 40.0, 0.5, "2 s of sight fills the alarm to 40")
	sim.pos = AWAY_POS
	var peak := sim.alarm
	for i in 89:
		sim.step(input)
	check(sim.alarm >= peak - 0.5, "the alarm holds during the drain delay")
	while sim.alarm > 0.0 and sim.tick < 1200:
		sim.step(input)
	check_near(sim.tick / 60.0, 8.5, 0.1, "the alarm is empty at 8.5 s")
	check_eq(sim.outcome, FloorSim.Outcome.RUNNING, "draining does not fail the floor")


func _check_alerts() -> void:
	var sim := _make_sim(1)
	sim.pos = SEEN_POS
	var input := SimInput.new()
	var alert_ticks: Array[int] = []
	var seen_events := 0
	for i in 290:
		for event in sim.step(input):
			if event.type == SimEvent.Type.ALERT:
				alert_ticks.append(sim.tick)
				check(event.camera_id == "cam_a", "alert names its camera")
				check(event.point.distance_to(SEEN_POS) < 40.0, "alert point is near the player")
			elif event.type == SimEvent.Type.SEEN_TICK:
				seen_events += 1
	check_eq(alert_ticks.size(), 3, "alerts at 0.5 s, 2.5 s and 4.5 s")
	if alert_ticks.size() == 3:
		check_near(alert_ticks[0] / 60.0, 0.5, 0.1, "first alert at 0.5 s")
		check_near((alert_ticks[1] - alert_ticks[0]) / 60.0, 2.0, 0.1, "alerts repeat every 2 s")
		check_near((alert_ticks[2] - alert_ticks[1]) / 60.0, 2.0, 0.1, "alerts repeat every 2 s")
	check(seen_events > 40, "a seen tick is reported per detection")


func _check_hidden_player_unseen() -> void:
	var sim := _make_sim(1)
	sim.pos = SEEN_POS
	sim.hidden = true
	var input := SimInput.new()
	for i in 120:
		sim.step(input)
	check_eq(sim.alarm, 0.0, "a hidden player never fills the alarm")
	check_eq(sim.feeds[0].signal_value, 0.0, "and sends nothing")
