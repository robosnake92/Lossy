class_name FloorLoader
extends RefCounted
## Loads and validates floor JSON. Problems are returned as strings in
## `FloorDef.errors`; nothing here logs an engine error.

const FLOORS_DIR := "res://data/floors"
const MAX_WIDTH := 24
const MAX_HEIGHT := 16
const CAMERA_IDS := ["cam_a", "cam_b", "cam_c"]
const JUNCTION_IDS := ["jbox_1", "jbox_2"]
const GUARD_IDS := ["guard_1", "guard_2"]
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func load_floor(floor_id: String) -> FloorDef:
	var path := "%s/%s.json" % [FLOORS_DIR, floor_id]
	if not FileAccess.file_exists(path):
		var missing := FloorDef.new()
		missing.id = floor_id
		missing.errors.append("floor file not found: " + path)
		return missing
	var def := parse_text(FileAccess.get_file_as_string(path))
	if def.id != floor_id:
		def.errors.append("id '%s' does not match file name '%s'" % [def.id, floor_id])
	return def


static func parse_text(text: String) -> FloorDef:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		var bad := FloorDef.new()
		bad.errors.append("floor file is not a JSON object")
		return bad
	return parse_dict(json.data)


static func parse_dict(data: Dictionary) -> FloorDef:
	var def := FloorDef.new()
	def.id = String(data.get("id", ""))
	if def.id == "":
		def.errors.append("missing id")
	def.spawn_surface = String(data.get("spawn_surface", ""))
	if def.spawn_surface != "" and not Surfaces.LEGEND.has(def.spawn_surface):
		def.errors.append("unknown spawn_surface '%s'" % def.spawn_surface)
		def.spawn_surface = ""
	if not _parse_rows(data, def):
		return def
	_parse_cameras(data, def)
	_parse_junctions(data, def)
	_parse_guards(data, def)
	_parse_route(data, def)
	_check_spatial_rules(def)
	return def


static func _parse_rows(data: Dictionary, def: FloorDef) -> bool:
	var raw: Variant = data.get("rows")
	if typeof(raw) != TYPE_ARRAY or (raw as Array).is_empty():
		def.errors.append("missing rows")
		return false
	for row in raw:
		def.rows.append(String(row))
	def.height = def.rows.size()
	def.width = def.rows[0].length()
	if def.width > MAX_WIDTH or def.height > MAX_HEIGHT:
		def.errors.append("floor is %dx%d, larger than %dx%d" % [def.width, def.height, MAX_WIDTH, MAX_HEIGHT])
	var spawns := 0
	var exits := 0
	for y in def.height:
		var row := def.rows[y]
		if row.length() != def.width:
			def.errors.append("row %d has length %d, expected %d" % [y, row.length(), def.width])
			return false
		for x in def.width:
			var ch := row[x]
			if not Surfaces.LEGEND.has(ch) and not FloorGrid.PROP_CHARS.has(ch):
				def.errors.append("unknown tile '%s' at (%d, %d)" % [ch, x, y])
				return false
			var on_border := x == 0 or y == 0 or x == def.width - 1 or y == def.height - 1
			if on_border and ch != "#":
				def.errors.append("border tile (%d, %d) is not a wall" % [x, y])
			if ch == "S":
				spawns += 1
			elif ch == "E":
				exits += 1
	if spawns != 1:
		def.errors.append("expected exactly one S, found %d" % spawns)
	if exits != 1:
		def.errors.append("expected exactly one E, found %d" % exits)
	return true


static func _parse_cameras(data: Dictionary, def: FloorDef) -> void:
	var raw: Array = data.get("cameras", [])
	if raw.size() < 1 or raw.size() > 3:
		def.errors.append("a floor needs 1-3 cameras, found %d" % raw.size())
	for entry in raw:
		var camera := FloorDef.CameraDef.new()
		camera.id = String(entry.get("id", ""))
		camera.quality = int(entry.get("quality", 0))
		var rect: Array = entry.get("rect", [])
		if camera.id not in CAMERA_IDS:
			def.errors.append("unknown camera id '%s'" % camera.id)
		elif def.camera_by_id(camera.id) != null:
			def.errors.append("duplicate camera id '%s'" % camera.id)
		if camera.quality < 1 or camera.quality > 99:
			def.errors.append("%s quality %d is outside 1-99 (100 is the diagnostic quality)" % [camera.id, camera.quality])
		if rect.size() != 4:
			def.errors.append("%s rect needs [x, y, w, h]" % camera.id)
			continue
		camera.rect = Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
		if not _is_multiple(camera.rect.position.x, 0.5) or not _is_multiple(camera.rect.position.y, 0.5):
			def.errors.append("%s rect origin is not a multiple of 0.5 tiles" % camera.id)
		if camera.rect.size.x <= 0 or camera.rect.size.y <= 0 \
				or not _is_multiple(camera.rect.size.x, 2.0) or not _is_multiple(camera.rect.size.y, 2.0):
			def.errors.append("%s rect size must be a positive even number of tiles" % camera.id)
		if camera.rect.size.x > 12.0 or camera.rect.size.y > 8.0:
			def.errors.append("%s rect is larger than 12x8 tiles" % camera.id)
		var bounds := Rect2(0, 0, def.width, def.height)
		if not bounds.encloses(camera.rect):
			def.errors.append("%s rect extends past the floor bounds" % camera.id)
		def.cameras.append(camera)


static func _parse_junctions(data: Dictionary, def: FloorDef) -> void:
	var raw: Array = data.get("junctions", [])
	if raw.size() > 2:
		def.errors.append("a floor has at most 2 junction boxes")
	var linked := {}
	for entry in raw:
		var junction := FloorDef.JunctionDef.new()
		junction.id = String(entry.get("id", ""))
		junction.camera = String(entry.get("camera", ""))
		var tile: Array = entry.get("tile", [])
		if tile.size() != 2:
			def.errors.append("%s needs a tile [x, y]" % junction.id)
			continue
		junction.tile = Vector2i(int(tile[0]), int(tile[1]))
		if junction.id not in JUNCTION_IDS:
			def.errors.append("unknown junction id '%s'" % junction.id)
		if def.camera_by_id(junction.camera) == null:
			def.errors.append("%s targets unknown camera '%s'" % [junction.id, junction.camera])
		if not _tile_is(def, junction.tile, "J"):
			def.errors.append("%s tile (%d, %d) is not a J" % [junction.id, junction.tile.x, junction.tile.y])
		if linked.has(junction.tile):
			def.errors.append("two junction entries share tile (%d, %d)" % [junction.tile.x, junction.tile.y])
		linked[junction.tile] = true
		def.junctions.append(junction)
	for y in def.height:
		for x in def.width:
			if def.rows[y][x] == "J" and not linked.has(Vector2i(x, y)):
				def.errors.append("J at (%d, %d) has no junctions entry" % [x, y])


static func _parse_guards(data: Dictionary, def: FloorDef) -> void:
	var raw: Array = data.get("guards", [])
	if raw.size() > 2:
		def.errors.append("a floor has at most 2 guards")
	for entry in raw:
		var guard := FloorDef.GuardDef.new()
		guard.id = String(entry.get("id", ""))
		if guard.id not in GUARD_IDS:
			def.errors.append("unknown guard id '%s'" % guard.id)
		for point in entry.get("waypoints", []):
			guard.waypoints.append(Vector2i(int(point[0]), int(point[1])))
		if guard.waypoints.size() < 2:
			def.errors.append("%s needs at least 2 waypoints" % guard.id)
		def.guards.append(guard)


static func _parse_route(data: Dictionary, def: FloorDef) -> void:
	for step in data.get("solver_route", []):
		if typeof(step) != TYPE_DICTIONARY or not (step as Dictionary).has("op"):
			def.errors.append("solver_route step without an op")
			continue
		def.solver_route.append(step)


static func _check_spatial_rules(def: FloorDef) -> void:
	var grid := FloorGrid.from_def(def)
	if def.rows[grid.spawn_tile.y][grid.spawn_tile.x] != "S" or def.rows[grid.exit_tile.y][grid.exit_tile.x] != "E":
		return
	var spawn_rect := Rect2(Vector2(grid.spawn_tile), Vector2.ONE)
	for camera in def.cameras:
		if camera.rect.intersects(spawn_rect):
			def.errors.append("spawn is inside %s's rectangle" % camera.id)
	var reach := reachable_tiles(grid, grid.spawn_tile)
	if not reach.has(grid.exit_tile):
		def.errors.append("exit is not reachable from spawn")
	for y in def.height:
		for x in def.width:
			var kind := grid.prop_at(x, y)
			if kind != FloorGrid.Prop.LOCKER and kind != FloorGrid.Prop.JUNCTION:
				continue
			var served := false
			for step in NEIGHBOURS:
				if reach.has(Vector2i(x, y) + step):
					served = true
			if not served:
				def.errors.append("no reachable walkable tile next to the prop at (%d, %d)" % [x, y])
	for guard in def.guards:
		for point in guard.waypoints:
			if not grid.in_bounds(point.x, point.y) or not reach.has(point):
				def.errors.append("%s waypoint (%d, %d) is not walkable and reachable" % [guard.id, point.x, point.y])


## Flood fill over 4-connected walkable tiles.
static func reachable_tiles(grid: FloorGrid, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var tile := queue[head]
		head += 1
		for step in NEIGHBOURS:
			var next := tile + step
			if seen.has(next) or not grid.is_walkable(next.x, next.y):
				continue
			seen[next] = true
			queue.append(next)
	return seen


static func _tile_is(def: FloorDef, tile: Vector2i, ch: String) -> bool:
	if tile.x < 0 or tile.y < 0 or tile.x >= def.width or tile.y >= def.height:
		return false
	return def.rows[tile.y][tile.x] == ch


static func _is_multiple(value: float, step: float) -> bool:
	return is_zero_approx(fposmod(value, step))
