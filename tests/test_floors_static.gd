extends "res://tests/test_case.gd"
## Every catalog floor loads cleanly and satisfies the static rules for its floor.

## Cameras, guards, junction boxes and lockers per floor, in play order.
const COUNTS := {
	"floor_01_lobby": [1, 0, 0, 0],
	"floor_02_corridor": [1, 0, 0, 0],
	"floor_03_mosaic": [1, 0, 0, 0],
	"floor_04_archive": [2, 1, 0, 3],
	"floor_05_server": [1, 1, 2, 1],
	"floor_06_twin_feeds": [2, 0, 1, 1],
	"floor_07_vault": [3, 2, 1, 2],
	"floor_08_uplink": [3, 2, 2, 2],
}


func run() -> void:
	check_eq(GameFlow.FLOOR_ORDER.size(), 8, "the game has eight floors")
	var camera_total := 0
	var guard_total := 0
	var box_total := 0
	var locker_total := 0
	for floor_id in GameFlow.FLOOR_ORDER:
		var def := FloorLoader.load_floor(floor_id)
		check_eq(def.errors, PackedStringArray(), "%s loads with no errors" % floor_id)
		if not def.errors.is_empty():
			continue
		var grid := FloorGrid.from_def(def)
		var lockers := _count_props(grid, FloorGrid.Prop.LOCKER)
		var counts: Array = COUNTS[floor_id]
		check_eq(def.cameras.size(), counts[0], "%s camera count" % floor_id)
		check_eq(def.guards.size(), counts[1], "%s guard count" % floor_id)
		check_eq(def.junctions.size(), counts[2], "%s junction box count" % floor_id)
		check_eq(lockers, counts[3], "%s locker count" % floor_id)
		camera_total += def.cameras.size()
		guard_total += def.guards.size()
		box_total += def.junctions.size()
		locker_total += lockers
		check(def.width <= 24 and def.height <= 16, "%s fits 24x16 tiles" % floor_id)
		check(not def.solver_route.is_empty(), "%s has a solver route" % floor_id)
		check(Strings.HINTS.has(floor_id), "%s has hint lines" % floor_id)
		check_eq(FloorLoader.FLOORS_DIR + "/" + floor_id + ".json", "%s/%s.json" % [FloorLoader.FLOORS_DIR, def.id],
				"%s file name matches its id" % floor_id)
	check_eq(camera_total, 14, "14 cameras in all")
	check_eq(guard_total, 6, "6 guards in all")
	check_eq(box_total, 6, "6 junction boxes in all")
	check_eq(locker_total, 9, "9 lockers in all")
	_check_corridor_exposure()
	_check_archive_lockers()
	_check_box_placement()
	_check_twin_feeds_overlap()


func _count_props(grid: FloorGrid, kind: int) -> int:
	var count := 0
	for y in grid.height:
		for x in grid.width:
			if grid.prop_at(x, y) == kind:
				count += 1
	return count


func _in_camera(def: FloorDef, camera_id: String, tile: Vector2i) -> bool:
	return def.camera_by_id(camera_id).rect.intersects(Rect2(Vector2(tile), Vector2.ONE))


## The fewest tiles any walk from spawn to exit spends inside `cam_a`'s rectangle must be 8
## or more on the corridor floor: there is no way around the camera.
func _check_corridor_exposure() -> void:
	var def := FloorLoader.load_floor("floor_02_corridor")
	var grid := FloorGrid.from_def(def)
	var cost := {grid.spawn_tile: 0}
	var open: Array[Vector2i] = [grid.spawn_tile]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if cost[open[i]] < cost[open[best]]:
				best = i
		var tile := open[best]
		open.remove_at(best)
		for step in FloorLoader.NEIGHBOURS:
			var next := tile + step
			if not grid.is_walkable(next.x, next.y):
				continue
			var through: int = cost[tile] + (1 if _in_camera(def, "cam_a", next) else 0)
			if not cost.has(next) or through < cost[next]:
				cost[next] = through
				open.append(next)
	check(cost.has(grid.exit_tile) and cost[grid.exit_tile] >= 8,
			"every walk across the corridor spends at least 8 tiles in cam_a's view (%s)" % cost.get(grid.exit_tile, -1))


## On the archive floor every locker has an adjacent walkable tile outside all camera
## rectangles, or on a grey rug.
func _check_archive_lockers() -> void:
	var def := FloorLoader.load_floor("floor_04_archive")
	var grid := FloorGrid.from_def(def)
	for y in grid.height:
		for x in grid.width:
			if grid.prop_at(x, y) != FloorGrid.Prop.LOCKER:
				continue
			var covered := true
			for step in FloorLoader.NEIGHBOURS:
				var next := Vector2i(x, y) + step
				if not grid.is_walkable(next.x, next.y):
					continue
				var inside := false
				for camera in def.cameras:
					inside = inside or _in_camera(def, camera.id, next)
				if not inside or def.rows[next.y][next.x] == "g":
					covered = false
			check(not covered, "archive locker at (%d, %d) has a tile outside the cameras' view or on grey rug" % [x, y])


## Floor 5's second box can only be reached from tiles inside its camera's rectangle, and
## its first box from outside; floor 8's second box likewise.
func _check_box_placement() -> void:
	for pair in [["floor_05_server", "jbox_1", false], ["floor_05_server", "jbox_2", true],
			["floor_08_uplink", "jbox_1", false], ["floor_08_uplink", "jbox_2", true],
			["floor_06_twin_feeds", "jbox_1", false]]:
		var def := FloorLoader.load_floor(pair[0])
		var grid := FloorGrid.from_def(def)
		var junction: FloorDef.JunctionDef = null
		for candidate in def.junctions:
			if candidate.id == pair[1]:
				junction = candidate
		var reach := FloorLoader.reachable_tiles(grid, grid.spawn_tile)
		var inside_only := true
		var any_outside := false
		for step in FloorLoader.NEIGHBOURS:
			var next := junction.tile + step
			if not reach.has(next):
				continue
			if _in_camera(def, junction.camera, next):
				continue
			inside_only = false
			any_outside = true
		check_eq(inside_only, pair[2], "%s %s is %s" % [pair[0], pair[1], "worked from inside its camera only" if pair[2] else "reachable from outside its camera"])
		check_eq(any_outside, not pair[2], "%s %s outside-access flag" % [pair[0], pair[1]])


## Twin Feeds: cam_b sits inside cam_a's area, offset by half a tile.
func _check_twin_feeds_overlap() -> void:
	var def := FloorLoader.load_floor("floor_06_twin_feeds")
	var a := def.camera_by_id("cam_a").rect
	var b := def.camera_by_id("cam_b").rect
	check(a.intersects(b), "cam_a and cam_b overlap")
	check(not is_zero_approx(fposmod(b.position.x - a.position.x, 1.0)), "cam_b's grid is offset from cam_a's by half a tile")
