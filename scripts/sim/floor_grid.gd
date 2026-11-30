class_name FloorGrid
extends RefCounted
## Tiles, walkability, surfaces and static props of one floor.

enum Prop { NONE, SPAWN, EXIT, LOCKER, JUNCTION }

const TILE := 32
const RASTER_PER_TILE := 8

const PROP_CHARS := {"S": Prop.SPAWN, "E": Prop.EXIT, "L": Prop.LOCKER, "J": Prop.JUNCTION}

var width: int = 0
var height: int = 0
## Surface index (into Surfaces.IDS) per tile, row-major.
var surface: PackedByteArray = PackedByteArray()
var prop: PackedByteArray = PackedByteArray()
var spawn_tile: Vector2i = Vector2i.ZERO
var exit_tile: Vector2i = Vector2i.ZERO
## Junction tiles whose box has been used up; they rasterize in the spent colour.
var spent: Dictionary = {}


static func from_def(def: FloorDef) -> FloorGrid:
	var grid := FloorGrid.new()
	grid.width = def.width
	grid.height = def.height
	grid.surface.resize(grid.width * grid.height)
	grid.prop.resize(grid.width * grid.height)
	var under_spawn: int = Surfaces.LEGEND.get(def.spawn_surface, Surfaces.SURF_CONCRETE_INDEX)
	for y in grid.height:
		var row := def.rows[y]
		for x in grid.width:
			var ch := row[x]
			var i := y * grid.width + x
			if Surfaces.LEGEND.has(ch):
				grid.surface[i] = Surfaces.LEGEND[ch]
			elif PROP_CHARS.has(ch):
				var kind: int = PROP_CHARS[ch]
				grid.prop[i] = kind
				grid.surface[i] = under_spawn if kind == Prop.SPAWN else Surfaces.SURF_CONCRETE_INDEX
				if kind == Prop.SPAWN:
					grid.spawn_tile = Vector2i(x, y)
				elif kind == Prop.EXIT:
					grid.exit_tile = Vector2i(x, y)
	return grid


func in_bounds(tx: int, ty: int) -> bool:
	return tx >= 0 and ty >= 0 and tx < width and ty < height


func surface_at(tx: int, ty: int) -> int:
	return surface[ty * width + tx]


func prop_at(tx: int, ty: int) -> int:
	return prop[ty * width + tx]


func is_wall(tx: int, ty: int) -> bool:
	return not in_bounds(tx, ty) or surface[ty * width + tx] == Surfaces.SURF_WALL_INDEX


## Walls, lockers and junction boxes block movement. Out of bounds is solid.
func is_solid(tx: int, ty: int) -> bool:
	if not in_bounds(tx, ty):
		return true
	var i := ty * width + tx
	if surface[i] == Surfaces.SURF_WALL_INDEX:
		return true
	return prop[i] == Prop.LOCKER or prop[i] == Prop.JUNCTION


func is_walkable(tx: int, ty: int) -> bool:
	return not is_solid(tx, ty)


static func tile_center(tile: Vector2i) -> Vector2:
	return Vector2(tile.x * TILE + TILE * 0.5, tile.y * TILE + TILE * 0.5)


## Colour of the static scene (surface plus props) at raster coordinate (rx, ry).
## Out-of-bounds coordinates read as wall.
func raster_color(rx: int, ry: int) -> Color:
	var tx := rx >> 3
	var ty := ry >> 3
	if not in_bounds(tx, ty):
		return Surfaces.COLOR_A[Surfaces.SURF_WALL_INDEX]
	var i := ty * width + tx
	match prop[i]:
		Prop.EXIT:
			return Surfaces.PROP_EXIT_COLOR
		Prop.LOCKER:
			var lx := rx & 7
			var ly := ry & 7
			if lx == 0 or ly == 0 or lx == 7 or ly == 7:
				return Surfaces.PROP_LOCKER_BORDER
			return Surfaces.PROP_LOCKER_COLOR
		Prop.JUNCTION:
			if spent.has(Vector2i(tx, ty)):
				return Surfaces.PROP_JUNCTION_SPENT_COLOR
			return Surfaces.PROP_JUNCTION_COLOR
	return Surfaces.color_at(surface[i], rx, ry)
