extends "res://tests/test_case.gd"
## Floor flow: clearing, restarting, the frozen outcome, and the archive floor.

const ARCHIVE := "floor_04_archive"


func run() -> void:
	_check_exit_clears()
	_check_step_after_outcome()
	_check_restart_state()
	_check_archive_static()
	_check_archive_solver()


func _sim(floor_id: String) -> FloorSim:
	return FloorSim.new(FloorLoader.load_floor(floor_id), Balance.new())


func _check_exit_clears() -> void:
	var sim := _sim("floor_00_test")
	var exit_centre := FloorGrid.tile_center(sim.grid.exit_tile)
	sim.pos = exit_centre + Vector2(-17.0, 0.0)
	sim.step(SimInput.new())
	check_eq(sim.outcome, FloorSim.Outcome.RUNNING, "next to the exit tile the floor is not cleared")
	sim.pos = exit_centre
	var cleared := 0
	for event in sim.step(SimInput.new()):
		if event.type == SimEvent.Type.CLEARED:
			cleared += 1
	check_eq(sim.outcome, FloorSim.Outcome.CLEARED, "the player's centre on the exit clears the floor")
	check_eq(cleared, 1, "one CLEARED event")


func _check_step_after_outcome() -> void:
	var sim := _sim("floor_00_test")
	sim.pos = FloorGrid.tile_center(sim.grid.exit_tile)
	sim.step(SimInput.new())
	var tick := sim.tick
	var pos := sim.pos
	var input := SimInput.new()
	input.move = Vector2.RIGHT
	input.interact_held = true
	var events := sim.step(input)
	check(events.is_empty(), "step() after an outcome emits nothing")
	check_eq(sim.tick, tick, "step() after an outcome does not advance time")
	check_eq(sim.pos, pos, "step() after an outcome does not move the player")


func _check_restart_state() -> void:
	var def := FloorLoader.load_floor("floor_00_test")
	var sim := FloorSim.new(def, Balance.new())
	var start_guard := sim.guards[0].pos
	sim.pos = Vector2(2.5 * 32.0, 3.5 * 32.0)
	var input := SimInput.new()
	input.interact_held = true
	for i in 130:
		sim.step(input)
	check(sim.junction_spent[0], "setup: the fixture's box was sabotaged")
	for i in 600:
		sim.step(SimInput.new())
	var started := Time.get_ticks_msec()
	var fresh := FloorSim.new(FloorLoader.load_floor("floor_00_test"), Balance.new())
	var elapsed := Time.get_ticks_msec() - started
	check(elapsed < 300, "building a fresh sim takes %d ms (< 300)" % elapsed)
	check_eq(fresh.alarm, 0.0, "a fresh sim has no alarm")
	check_eq(fresh.tick, 0, "a fresh sim starts at tick 0")
	check_eq(fresh.outcome, FloorSim.Outcome.RUNNING, "a fresh sim is running")
	check(not fresh.junction_spent[0] and fresh.grid.spent.is_empty(), "a fresh sim has unspent boxes")
	check_eq(fresh.guards[0].pos, start_guard, "a fresh sim has guards at their start")
	check_eq(fresh.guards[0].mode, GuardSim.Mode.PATROL, "a fresh sim has guards on patrol")
	check_eq(fresh.feeds[0].quality, def.cameras[0].quality, "a fresh sim has cameras at their authored quality")
	check(not fresh.hidden, "a fresh sim has no hidden player")


func _check_archive_static() -> void:
	var def := FloorLoader.load_floor(ARCHIVE)
	check_eq(def.errors, PackedStringArray(), "the archive loads without errors")
	check_eq(def.cameras.size(), 2, "the archive has two cameras")
	check_eq(def.guards.size(), 1, "the archive has one guard")
	check_eq(def.junctions.size(), 0, "the archive has no junction boxes")
	var grid := FloorGrid.from_def(def)
	var reach := FloorLoader.reachable_tiles(grid, grid.spawn_tile)
	var lockers := 0
	for y in def.height:
		for x in def.width:
			if grid.prop_at(x, y) != FloorGrid.Prop.LOCKER:
				continue
			lockers += 1
			var safe := false
			for step in FloorLoader.NEIGHBOURS:
				var tile := Vector2i(x, y) + step
				if not reach.has(tile):
					continue
				var covered := false
				for camera in def.cameras:
					covered = covered or camera.rect.has_point(Vector2(tile) + Vector2(0.5, 0.5))
				safe = safe or not covered or grid.surface_at(tile.x, tile.y) == Surfaces.LEGEND["g"]
			check(safe, "locker (%d, %d) has a neighbour outside every camera or on grey rug" % [x, y])
	check_eq(lockers, 3, "the archive has three lockers")


func _check_archive_solver() -> void:
	var def := FloorLoader.load_floor(ARCHIVE)
	var report := SimRunner.run_solver(def, Balance.new(), 150.0)
	check_eq(report["outcome"], FloorSim.Outcome.CLEARED, "the archive's authored route clears it")
	check(report["route_finished"] or report["outcome"] == FloorSim.Outcome.CLEARED, "the route ran to the exit")
	check(report["time"] >= 30.0 and report["time"] <= 150.0, "the route takes %.1f s (30-150 s)" % report["time"])
	check(report["peak_alarm"] < 90.0, "the route peaks at %.0f alarm, well short of failing" % report["peak_alarm"])
	check(report["alerts"] >= 1, "the route accepts at least one exposure")
	var no_hide := SolverBot.new(_without_ops(def.solver_route, ["hide", "unhide", "wait_guard_away"]))
	var sim := FloorSim.new(def, Balance.new())
	while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < 150 * 60 and not no_hide.finished():
		sim.step(no_hide.next_input(sim))
	check_eq(sim.outcome, FloorSim.Outcome.FAILED_CAUGHT, "skipping the locker gets the player intercepted")


func _without_ops(route: Array[Dictionary], ops: Array) -> Array[Dictionary]:
	var kept: Array[Dictionary] = []
	for step in route:
		if not ops.has(step["op"]):
			kept.append(step)
	return kept
