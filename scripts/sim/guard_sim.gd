class_name GuardSim
extends RefCounted
## One guard: patrols a closed loop of tile centres, walks to an alert, waits there
## and returns to the nearest point of its route. Guards have no vision.

enum Mode { PATROL, RESPOND, INVESTIGATE, RETURN }

const DT := 1.0 / 60.0

var id: String = ""
var pos: Vector2 = Vector2.ZERO
var mode: Mode = Mode.PATROL
## Unit vector of the last movement; drawn as the facing notch.
var facing: Vector2 = Vector2.RIGHT
## Closed patrol loop as tile centres (the last point connects back to the first).
var loop: PackedVector2Array = PackedVector2Array()
## Length of one lap in world px.
var loop_length: float = 0.0

var _grid: FloorGrid
var _balance: Balance
var _loop_tiles: Dictionary = {}
var _next_index: int = 1
var _path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _wait_ticks: int = 0
var _rejoin_index: int = 0


func _init(def: FloorDef.GuardDef, grid: FloorGrid, balance: Balance) -> void:
	id = def.id
	_grid = grid
	_balance = balance
	_build_loop(def.waypoints)
	pos = loop[0] if not loop.is_empty() else Vector2.ZERO


func is_responding() -> bool:
	return mode == Mode.RESPOND or mode == Mode.INVESTIGATE


func tile() -> Vector2i:
	return Vector2i(floori(pos.x / FloorGrid.TILE), floori(pos.y / FloorGrid.TILE))


## Seconds one lap takes at patrol speed.
func patrol_period() -> float:
	return loop_length / _balance.guard_speed


## True when the guard's body overlaps the square of half-size `half` around `center`.
func overlaps(center: Vector2, half: float) -> bool:
	var reach := _balance.guard_size * 0.5 + half
	return absf(pos.x - center.x) < reach and absf(pos.y - center.y) < reach


## Tile path length to `target`, or -1 when it can't be reached.
func path_length_to(target: Vector2i) -> int:
	var path := Pathfinder.find_path(_grid, tile(), target)
	return path.size() - 1 if not path.is_empty() else -1


## Drops the current task and walks to `target` at alert speed. False when unreachable.
func respond_to(target: Vector2i) -> bool:
	var path := Pathfinder.find_path(_grid, tile(), target)
	if path.is_empty():
		return false
	_path = _centres(path)
	_path_index = 0
	mode = Mode.RESPOND
	return true


func step() -> void:
	if loop.size() < 2 or loop_length <= 0.0:
		return
	match mode:
		Mode.PATROL:
			_next_index = _walk(loop, _next_index, _balance.guard_speed * DT, true)
		Mode.RESPOND:
			_path_index = _walk(_path, _path_index, _balance.guard_alert_speed * DT, false)
			if _path_index >= _path.size():
				mode = Mode.INVESTIGATE
				_wait_ticks = roundi(_balance.investigate_time * 60.0)
		Mode.INVESTIGATE:
			_wait_ticks -= 1
			if _wait_ticks <= 0:
				_begin_return()
		Mode.RETURN:
			_path_index = _walk(_path, _path_index, _balance.guard_speed * DT, false)
			if _path_index >= _path.size():
				mode = Mode.PATROL
				_next_index = (_rejoin_index + 1) % loop.size()


func _begin_return() -> void:
	var path := Pathfinder.path_to_any(_grid, tile(), _loop_tiles)
	if path.is_empty():
		mode = Mode.PATROL
		return
	_rejoin_index = _loop_tiles[path[path.size() - 1]]
	_path = _centres(path)
	_path_index = 0
	mode = Mode.RETURN


func _build_loop(waypoints: Array[Vector2i]) -> void:
	var tiles: Array[Vector2i] = []
	for i in waypoints.size():
		var leg := Pathfinder.find_path(_grid, waypoints[i], waypoints[(i + 1) % waypoints.size()])
		for j in leg.size() - 1:
			tiles.append(leg[j])
	for i in tiles.size():
		if not _loop_tiles.has(tiles[i]):
			_loop_tiles[tiles[i]] = i
		loop.append(FloorGrid.tile_center(tiles[i]))
	for i in loop.size():
		loop_length += loop[i].distance_to(loop[(i + 1) % loop.size()])


static func _centres(tiles: Array[Vector2i]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for tile_pos in tiles:
		points.append(FloorGrid.tile_center(tile_pos))
	return points


## Moves along `points` from the point at `index`, spending `distance` px. Returns the
## index of the point still being approached.
func _walk(points: PackedVector2Array, index: int, distance: float, wrap: bool) -> int:
	var left := distance
	while index < points.size():
		var target := points[index]
		var gap := pos.distance_to(target)
		if gap > left:
			facing = (target - pos) / gap
			pos += facing * left
			return index
		if gap > 0.0:
			facing = (target - pos) / gap
		pos = target
		left -= gap
		index += 1
		if wrap:
			index %= points.size()
	return index
