extends "res://tests/test_case.gd"
## Junction boxes: hold-to-sabotage, diagnostic mode, quality steps and spent boxes.

const ROWS: Array = [
	"##############",
	"#S...........#",
	"#.....gggg...#",
	"#..J..gJgg...#",
	"#.....gggg...#",
	"#............#",
	"#............#",
	"##############",
]
## Standing above jbox_1 (outside the camera) and crouched above jbox_2 (inside it).
const BESIDE_OUTER := Vector2(112.0, 80.0)
const BESIDE_INNER := Vector2(240.0, 84.0)


func run() -> void:
	_check_hold_completes_and_steps()
	_check_early_release_resets()
	_check_diagnostic_sees_crouched_player()
	_check_spent_box_is_inert()
	_check_quality_floor()


func _make_sim(quality: int) -> FloorSim:
	var data := {
		"id": "t",
		"rows": ROWS,
		"cameras": [{"id": "cam_a", "rect": [4, 1, 6, 4], "quality": quality}],
		"junctions": [
			{"id": "jbox_1", "tile": [3, 3], "camera": "cam_a"},
			{"id": "jbox_2", "tile": [7, 3], "camera": "cam_a"},
		],
	}
	return FloorSim.new(FloorLoader.parse_dict(data), Balance.new())


func _hold(sim: FloorSim, ticks: int, crouch: bool = false) -> Array[SimEvent]:
	var input := SimInput.new()
	input.interact_held = true
	input.crouch = crouch
	var all: Array[SimEvent] = []
	for i in ticks:
		all.append_array(sim.step(input))
	return all


func _release(sim: FloorSim, ticks: int, crouch: bool = false) -> void:
	var input := SimInput.new()
	input.crouch = crouch
	for i in ticks:
		sim.step(input)


func _count(events: Array[SimEvent], type: SimEvent.Type) -> int:
	var count := 0
	for event in events:
		if event.type == type:
			count += 1
	return count


func _check_hold_completes_and_steps() -> void:
	var sim := _make_sim(95)
	var feed := sim.feeds[0]
	sim.pos = BESIDE_OUTER
	var events := _hold(sim, 60)
	check(feed.is_diagnosing(), "holding a box puts its camera in diagnostic mode")
	check_eq(feed.quality, 100, "diagnostic quality is 100 while held")
	check_near(sim.sabotage_fraction(), 0.5, 0.02, "half the hold fills the ring halfway")
	events.append_array(_hold(sim, 60))
	check(sim.junction_spent[0], "a 2.0 s hold completes the box")
	check_eq(_count(events, SimEvent.Type.SABOTAGE_DONE), 1, "one SABOTAGE_DONE event")
	check_eq(feed.base_quality, 65, "first box drops 95 to 65")
	check_eq(feed.quality, 65, "the camera runs at the lowered quality afterwards")
	check(sim.grid.spent.has(Vector2i(3, 3)), "the spent box is recorded in the grid")
	_release(sim, 2)
	sim.pos = BESIDE_INNER
	_hold(sim, 120, true)
	check(sim.junction_spent[1], "the second box completes")
	check_eq(feed.base_quality, 35, "second box drops 65 to 35")


func _check_early_release_resets() -> void:
	var sim := _make_sim(95)
	var feed := sim.feeds[0]
	sim.pos = BESIDE_OUTER
	var events := _hold(sim, 114)
	_release(sim, 1)
	check(not sim.junction_spent[0], "releasing at 1.9 s leaves the box intact")
	check_eq(sim.sabotage_fraction(), 0.0, "releasing resets progress")
	check_eq(feed.quality, 95, "releasing restores the camera quality")
	check(not feed.is_diagnosing(), "releasing leaves diagnostic mode")
	events = _hold(sim, 114)
	check(not sim.junction_spent[0], "progress restarts from zero after a release")
	check_eq(_count(events, SimEvent.Type.SABOTAGE_DONE), 0, "no completion event before 2.0 s")
	_hold(sim, 6)
	check(sim.junction_spent[0], "the box completes once held for the full time")


func _check_diagnostic_sees_crouched_player() -> void:
	var sim := _make_sim(45)
	var feed := sim.feeds[0]
	sim.pos = BESIDE_INNER
	_release(sim, 12, true)
	check(not sim.is_seen_by(feed), "a crouched player on grey is unseen at q45 before the hold")
	_hold(sim, 12, true)
	check(feed.is_diagnosing(), "the camera is diagnosing during the hold")
	check(sim.is_seen_by(feed), "diagnostic mode sees the crouched player on grey")


func _check_spent_box_is_inert() -> void:
	var sim := _make_sim(95)
	var feed := sim.feeds[0]
	sim.pos = BESIDE_OUTER
	_hold(sim, 120)
	var events := _hold(sim, 60)
	check(not feed.is_diagnosing(), "holding a spent box does not trigger diagnostics")
	check_eq(feed.quality, 65, "a spent box leaves the quality alone")
	check_eq(_count(events, SimEvent.Type.SABOTAGE_PROGRESS), 0, "a spent box reports no progress")
	check_eq(sim.sabotage_fraction(), 0.0, "a spent box has no progress ring")


func _check_quality_floor() -> void:
	var sim := _make_sim(10)
	var feed := sim.feeds[0]
	sim.pos = BESIDE_OUTER
	_hold(sim, 120)
	check_eq(feed.base_quality, 5, "quality 10 drops to the floor of 5")
	_release(sim, 2)
	sim.pos = BESIDE_INNER
	_hold(sim, 120, true)
	check_eq(feed.base_quality, 5, "the floor holds at 5 for a further box")
