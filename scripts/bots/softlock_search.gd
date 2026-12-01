class_name SoftlockSearch
extends RefCounted
## Static and dynamic soft-lock checks for one floor.
##
## The static search walks states (tile, spent junction boxes, hidden). Moves are a
## 4-neighbour step, entering or leaving an adjacent locker, and finishing an adjacent
## unspent box. Camera sight is ignored: the question is whether the layout can trap the
## player, not whether the alarm allows the walk.

const WALK_SECONDS := 60.0
const WALK_COUNT := 200
const WALK_SEED := 20261201
const HOLD_TICKS := 8


## Problems found in the floor's layout; empty when there are none.
static func check(def: FloorDef) -> PackedStringArray:
	var problems := PackedStringArray()
	var grid := FloorGrid.from_def(def)
	var boxes := _box_neighbours(def, grid)
	var graph := _explore(grid, boxes)
	var reached: Dictionary = graph["reached"]
	var stuck := _states_without_exit(graph, grid)
	if not stuck.is_empty():
		problems.append("%s: %d states cannot reach the exit, first %s" % [def.id, stuck.size(), _describe(reached[stuck[0]])])
	var seen_tiles := {}
	for state: State in reached.values():
		seen_tiles[state.tile] = true
	for tile in _prop_tiles(grid, FloorGrid.Prop.LOCKER):
		if not _touches(seen_tiles, grid, tile):
			problems.append("%s: locker %s is unreachable" % [def.id, tile])
	for i in def.junctions.size():
		if not _box_finishable(i, reached):
			problems.append("%s: junction %s is unreachable" % [def.id, def.junctions[i].id])
	for guard in def.guards:
		for waypoint in guard.waypoints:
			if not seen_tiles.has(waypoint):
				problems.append("%s: %s waypoint %s is unreachable" % [def.id, guard.id, waypoint])
	if not seen_tiles.has(grid.exit_tile):
		problems.append("%s: the exit is unreachable" % def.id)
	for camera in def.cameras:
		var spawn := Rect2(Vector2(grid.spawn_tile), Vector2.ONE)
		if camera.rect.intersects(spawn):
			problems.append("%s: the spawn tile is inside %s" % [def.id, camera.id])
	return problems


## Random-walk sims on the real FloorSim. Reports NaN state and positions outside the floor;
## script errors surface through the test runner's error collector.
static func dynamic_check(def: FloorDef, balance: Balance, walks: int = WALK_COUNT,
		seconds: float = WALK_SECONDS) -> PackedStringArray:
	var problems := PackedStringArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = WALK_SEED
	var limit := roundi(seconds * 60.0)
	for walk in walks:
		var sim := FloorSim.new(def, balance)
		var direction := Vector2.ZERO
		var crouch := false
		var interact := 0
		while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < limit:
			if sim.tick % 30 == 0:
				direction = Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
				crouch = rng.randf() < 0.3
				interact = HOLD_TICKS if rng.randf() < 0.25 else 0
			var input := SimInput.new()
			input.move = direction
			input.crouch = crouch
			input.interact_held = interact > 0
			input.interact_pressed = interact == HOLD_TICKS
			interact = maxi(interact - 1, 0)
			sim.step(input)
			var out_of_floor := not Rect2(0, 0, def.width * FloorGrid.TILE, def.height * FloorGrid.TILE).has_point(sim.pos)
			if is_nan(sim.pos.x) or is_nan(sim.pos.y) or is_nan(sim.alarm) or out_of_floor:
				problems.append("%s: walk %d left a valid state at tick %d" % [def.id, walk, sim.tick])
				break
	return problems


class State extends RefCounted:
	var tile: Vector2i
	var spent: int
	var hidden: bool

	func _init(at: Vector2i, spent_mask: int, is_hidden: bool) -> void:
		tile = at
		spent = spent_mask
		hidden = is_hidden

	func key() -> int:
		return ((tile.y * 64 + tile.x) << 20) | (spent << 1) | int(hidden)


## Per junction index, the walkable tiles from which the box can be sabotaged.
static func _box_neighbours(def: FloorDef, grid: FloorGrid) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for junction in def.junctions:
		var tiles := {}
		for step in Pathfinder.STEPS:
			var next := junction.tile + step
			if grid.is_walkable(next.x, next.y):
				tiles[next] = true
		out.append(tiles)
	return out


## Breadth-first exploration. Returns {reached: Dictionary key -> State, edges: key -> keys}.
static func _explore(grid: FloorGrid, boxes: Array[Dictionary]) -> Dictionary:
	var start := State.new(grid.spawn_tile, 0, false)
	var reached := {start.key(): start}
	var edges := {}
	var queue: Array[State] = [start]
	var head := 0
	while head < queue.size():
		var state := queue[head]
		head += 1
		var next_states: Array[State] = []
		if state.hidden:
			next_states.append(State.new(state.tile, state.spent, false))
		else:
			for step in Pathfinder.STEPS:
				var next := state.tile + step
				if grid.is_walkable(next.x, next.y):
					next_states.append(State.new(next, state.spent, false))
				elif grid.in_bounds(next.x, next.y) and grid.prop_at(next.x, next.y) == FloorGrid.Prop.LOCKER:
					next_states.append(State.new(state.tile, state.spent, true))
			for i in boxes.size():
				if state.spent & (1 << i) == 0 and boxes[i].has(state.tile):
					next_states.append(State.new(state.tile, state.spent | (1 << i), false))
		var keys: Array[int] = []
		for next_state in next_states:
			var key := next_state.key()
			keys.append(key)
			if not reached.has(key):
				reached[key] = next_state
				queue.append(next_state)
		edges[state.key()] = keys
	return {"reached": reached, "edges": edges}


## Keys of reached states from which no exit state is reachable (reverse search from the exit).
static func _states_without_exit(graph: Dictionary, grid: FloorGrid) -> Array[int]:
	var reached: Dictionary = graph["reached"]
	var edges: Dictionary = graph["edges"]
	var incoming := {}
	for key in edges:
		for next_key in edges[key]:
			if not incoming.has(next_key):
				incoming[next_key] = [] as Array[int]
			incoming[next_key].append(key)
	var good := {}
	var queue: Array[int] = []
	for key in reached:
		if reached[key].tile == grid.exit_tile:
			good[key] = true
			queue.append(key)
	var head := 0
	while head < queue.size():
		for previous in incoming.get(queue[head], []):
			if not good.has(previous):
				good[previous] = true
				queue.append(previous)
		head += 1
	var stuck: Array[int] = []
	for key in reached:
		if not good.has(key):
			stuck.append(key)
	return stuck


static func _box_finishable(index: int, reached: Dictionary) -> bool:
	for state in reached.values():
		if state.spent & (1 << index) != 0:
			return true
	return false


static func _prop_tiles(grid: FloorGrid, kind: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in grid.height:
		for x in grid.width:
			if grid.prop_at(x, y) == kind:
				out.append(Vector2i(x, y))
	return out


static func _touches(tiles: Dictionary, grid: FloorGrid, prop_tile: Vector2i) -> bool:
	for step in Pathfinder.STEPS:
		if tiles.has(prop_tile + step):
			return true
	return false


static func _describe(state: State) -> String:
	return "(tile %s, spent %d, hidden %s)" % [state.tile, state.spent, state.hidden]
