extends "res://tests/test_case.gd"
## Player movement: speeds, wall collision, crouch rules and determinism.

const ROOM: Array = [
	"############",
	"#..........#",
	"#.S........#",
	"#..........#",
	"#..........#",
	"############",
]


func run() -> void:
	_check_speeds()
	_check_wall_collision()
	_check_stand_up_rule()
	_check_determinism()


func _make_sim(rows: Array = ROOM) -> FloorSim:
	var data := {"id": "t", "rows": rows, "cameras": [{"id": "cam_a", "rect": [0, 0, 2, 2], "quality": 50}]}
	var balance := Balance.new()
	balance.alarm_fill = 0.0
	return FloorSim.new(FloorLoader.parse_dict(data), balance)


func _run(sim: FloorSim, ticks: int, move: Vector2, crouch: bool = false) -> void:
	var input := SimInput.new()
	input.move = move
	input.crouch = crouch
	for i in ticks:
		sim.step(input)


func _check_speeds() -> void:
	var sim := _make_sim()
	var start := sim.pos
	_run(sim, 60, Vector2.RIGHT)
	check_near(sim.pos.x - start.x, 96.0, 0.5, "1 s standing moves 96 px")
	check_near(sim.pos.y, start.y, 0.001, "no drift on y")
	check(not sim.crouched, "standing without crouch input")

	var crouch_sim := _make_sim()
	var crouch_start := crouch_sim.pos
	_run(crouch_sim, 60, Vector2.RIGHT, true)
	check_near(crouch_sim.pos.x - crouch_start.x, 40.0, 0.5, "1 s crouched moves 40 px")
	check(crouch_sim.crouched, "crouch input crouches")
	check_near(crouch_sim.player_half(), 6.0, 0.001, "crouched body is 12 px")

	var diag := _make_sim()
	var diag_start := diag.pos
	_run(diag, 30, Vector2(1, 1))
	check_near((diag.pos - diag_start).length(), 48.0, 0.5, "diagonal input is normalized")


func _check_wall_collision() -> void:
	var sim := _make_sim()
	_run(sim, 300, Vector2.RIGHT)
	check_near(sim.pos.x + sim.player_half(), 11.0 * 32.0, 0.001, "flush against the right wall")
	_run(sim, 300, Vector2.LEFT)
	check_near(sim.pos.x - sim.player_half(), 32.0, 0.001, "flush against the left wall")
	_run(sim, 300, Vector2.UP)
	check_near(sim.pos.y - sim.player_half(), 32.0, 0.001, "flush against the top wall")
	_run(sim, 300, Vector2.DOWN)
	check_near(sim.pos.y + sim.player_half(), 5.0 * 32.0, 0.001, "flush against the bottom wall")
	var slide := _make_sim()
	_run(slide, 300, Vector2(1, 0.2))
	check_near(slide.pos.x + slide.player_half(), 11.0 * 32.0, 0.001, "diagonal into a wall slides along it")
	check(slide.pos.y > 80.0, "the free axis keeps moving")


func _check_stand_up_rule() -> void:
	var sim := _make_sim()
	_run(sim, 300, Vector2.LEFT, true)
	check_near(sim.pos.x - 6.0, 32.0, 0.001, "crouched body flush with the wall")
	_run(sim, 5, Vector2.ZERO, false)
	check(sim.crouched, "cannot stand with a wall inside the standing body")
	_run(sim, 5, Vector2.RIGHT, false)
	check(sim.crouched, "still crouched while the standing body would clip")
	_run(sim, 30, Vector2.RIGHT, false)
	check(not sim.crouched, "stands once there is room")


func _check_determinism() -> void:
	var first := _scripted_run()
	var second := _scripted_run()
	check_eq(first, second, "identical inputs give an identical final position")
	check(first != Vector2(48.0, 80.0), "the script actually moved the player")


func _scripted_run() -> Vector2:
	var sim := _make_sim()
	var moves := [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 0.5), Vector2.UP, Vector2.ZERO]
	var input := SimInput.new()
	for t in 600:
		input.move = moves[(t / 37) % moves.size()]
		input.crouch = (t / 90) % 3 == 1
		sim.step(input)
	return sim.pos
