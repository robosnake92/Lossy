class_name StraightBot
extends RefCounted
## Walks the shortest tile path from the spawn to the exit, standing, using no tools.

var _path: Array[Vector2i] = []
var _index: int = 1


func _init(grid: FloorGrid) -> void:
	_path = Pathfinder.find_path(grid, grid.spawn_tile, grid.exit_tile)


func next_input(sim: FloorSim) -> SimInput:
	var input := SimInput.new()
	while _index < _path.size() and sim.pos.distance_to(FloorGrid.tile_center(_path[_index])) <= 0.001:
		_index += 1
	if _index >= _path.size():
		return input
	var gap := FloorGrid.tile_center(_path[_index]) - sim.pos
	var reach := sim.balance.speed_stand * FloorSim.DT
	input.move = gap / reach if gap.length() < reach else gap.normalized()
	return input
