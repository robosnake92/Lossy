class_name Pathfinder
extends RefCounted
## Shortest 4-connected paths over walkable tiles. Neighbour order is fixed, so results
## are deterministic.

const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Tiles from `from` to `to` inclusive, or an empty array when `to` is unreachable.
static func find_path(grid: FloorGrid, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return path_to_any(grid, from, {to: true})


## Shortest path from `from` to the nearest tile that is a key of `targets`.
static func path_to_any(grid: FloorGrid, from: Vector2i, targets: Dictionary) -> Array[Vector2i]:
	var parent := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	var found := Vector2i(-1, -1)
	if targets.has(from):
		found = from
	while found.x < 0 and head < queue.size():
		var tile := queue[head]
		head += 1
		for step in STEPS:
			var next := tile + step
			if parent.has(next) or not grid.is_walkable(next.x, next.y):
				continue
			parent[next] = tile
			if targets.has(next):
				found = next
				break
			queue.append(next)
	var path: Array[Vector2i] = []
	if found.x < 0:
		return path
	var at := found
	while at != from:
		path.append(at)
		at = parent[at]
	path.append(from)
	path.reverse()
	return path


## The walkable tile whose centre is nearest to `point` (world px).
static func nearest_walkable(grid: FloorGrid, point: Vector2) -> Vector2i:
	var home := Vector2i(floori(point.x / FloorGrid.TILE), floori(point.y / FloorGrid.TILE))
	if grid.is_walkable(home.x, home.y):
		return home
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for radius in range(1, maxi(grid.width, grid.height)):
		for ty in range(home.y - radius, home.y + radius + 1):
			for tx in range(home.x - radius, home.x + radius + 1):
				if not grid.is_walkable(tx, ty):
					continue
				var distance := point.distance_squared_to(FloorGrid.tile_center(Vector2i(tx, ty)))
				if distance < best_distance:
					best_distance = distance
					best = Vector2i(tx, ty)
		if best.x >= 0:
			break
	return best
