extends "res://tests/test_case.gd"
## Lockers: entering, hidden state, leaving and range.

const ROWS: Array = [
	"##############",
	"#S...........#",
	"#............#",
	"#.....L......#",
	"#............#",
	"#............#",
	"##############",
]
const LOCKER := Vector2i(6, 3)


func run() -> void:
	_check_hidden_is_unseen()
	_check_movement_ignored()
	_check_exit_tile()
	_check_range()
	_check_exit_waits_for_guard()


func _make_sim() -> FloorSim:
	var cameras := [{"id": "cam_a", "rect": [4, 1, 6, 4], "quality": 45}]
	var def := FloorLoader.parse_dict({"id": "t", "rows": ROWS, "cameras": cameras})
	return FloorSim.new(def, Balance.new())


## A sim with the player standing left of the locker, touching distance away.
func _beside_locker() -> FloorSim:
	var sim := _make_sim()
	sim.pos = Vector2(LOCKER.x * 32 - 10 - 2, LOCKER.y * 32 + 16)
	return sim


func _press(sim: FloorSim) -> void:
	var input := SimInput.new()
	input.interact_pressed = true
	sim.step(input)


func _idle(sim: FloorSim, ticks: int, move: Vector2 = Vector2.ZERO) -> void:
	var input := SimInput.new()
	input.move = move
	for i in ticks:
		sim.step(input)


func _check_hidden_is_unseen() -> void:
	var sim := _beside_locker()
	_idle(sim, 12)
	var seen := false
	for feed in sim.feeds:
		seen = seen or sim.is_seen_by(feed)
	check(seen, "a standing player beside the locker is seen on concrete")
	_press(sim)
	_idle(sim, 12)
	check(sim.hidden, "interact within range enters the locker")
	for feed in sim.feeds:
		check_eq(feed.signal_value, 0.0, "hidden: signal is zero on %s" % feed.id)
		check_eq(feed.max_block, Vector2i(-1, -1), "hidden: no strongest block on %s" % feed.id)
		check(_all_zero(feed.block_scores),
				"hidden: every block scores zero on %s" % feed.id)


func _all_zero(scores: PackedFloat32Array) -> bool:
	for score in scores:
		if score != 0.0:
			return false
	return true


func _check_movement_ignored() -> void:
	var sim := _beside_locker()
	_press(sim)
	var before := sim.pos
	_idle(sim, 30, Vector2.RIGHT)
	check_eq(sim.pos, before, "movement input is ignored while hidden")
	check_eq(sim.pos, FloorGrid.tile_center(LOCKER), "a hidden player sits at the locker's centre")


func _check_exit_tile() -> void:
	var sim := _beside_locker()
	var entry := Vector2i(floori(sim.pos.x / 32.0), floori(sim.pos.y / 32.0))
	_press(sim)
	_press(sim)
	check(not sim.hidden, "interact again leaves the locker")
	check_eq(sim.pos, FloorGrid.tile_center(entry), "leaving returns the player to the entry tile")


func _check_range() -> void:
	var sim := _make_sim()
	sim.pos = Vector2(LOCKER.x * 32 - 10 - 20, LOCKER.y * 32 + 16)
	_press(sim)
	check(not sim.hidden, "entering is impossible from outside interact_range")
	sim.pos = Vector2(LOCKER.x * 32 - 10 - sim.balance.interact_range + 0.5, LOCKER.y * 32 + 16)
	_press(sim)
	check(sim.hidden, "entering works just inside interact_range")


func _check_exit_waits_for_guard() -> void:
	var cameras := [{"id": "cam_a", "rect": [4, 1, 6, 4], "quality": 45}]
	var guards := [{"id": "guard_1", "waypoints": [[1, 5], [12, 5]]}]
	var def := FloorLoader.parse_dict({"id": "t", "rows": ROWS, "cameras": cameras, "guards": guards})
	var sim := FloorSim.new(def, Balance.new())
	sim.pos = Vector2(LOCKER.x * 32 - 10 - 2, LOCKER.y * 32 + 16)
	var entry := Vector2i(floori(sim.pos.x / 32.0), floori(sim.pos.y / 32.0))
	_press(sim)
	check(sim.hidden, "setup: the player is in the locker")
	var guard := sim.guards[0]
	guard.pos = FloorGrid.tile_center(entry)
	_press(sim)
	for i in 30:
		guard.pos = FloorGrid.tile_center(entry)
		_idle(sim, 1)
	check(sim.hidden, "leaving waits while a guard stands on the entry tile")
	guard.pos = FloorGrid.tile_center(entry + Vector2i(0, 2))
	_idle(sim, 1)
	check(not sim.hidden, "the pending exit completes once the tile is free")
	check_eq(sim.pos, FloorGrid.tile_center(entry), "the delayed exit still returns to the entry tile")
