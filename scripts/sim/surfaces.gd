class_name Surfaces
extends RefCounted
## Surface patterns and catalog colours. Patterns are evaluated in world raster
## coordinates, so every camera and the world view see the same pixel.

enum Pattern { FLAT, CHECKER, HASH, STRIPES }

const WALL := &"surf_wall"
const CONCRETE := &"surf_concrete"
const RUG_GREY := &"surf_rug_grey"
const RUG_OLIVE := &"surf_rug_olive"
const TILE_TEAL := &"surf_tile_teal"
const CARPET_RED := &"surf_carpet_red"
const TILE_CHECKER := &"surf_tile_checker"
const TERRAZZO := &"surf_terrazzo"
const STRIPE_BLUE := &"surf_stripe_blue"

const IDS: Array[StringName] = [
	WALL, CONCRETE, RUG_GREY, RUG_OLIVE, TILE_TEAL, CARPET_RED,
	TILE_CHECKER, TERRAZZO, STRIPE_BLUE,
]

## Legend character to surface index in IDS.
const LEGEND := {
	"#": 0, ".": 1, "g": 2, "o": 3, "t": 4, "r": 5, "k": 6, "z": 7, "s": 8,
}

const PATTERNS: Array[int] = [
	Pattern.FLAT, Pattern.FLAT, Pattern.FLAT, Pattern.FLAT, Pattern.FLAT, Pattern.FLAT,
	Pattern.CHECKER, Pattern.HASH, Pattern.STRIPES,
]

const COLOR_A: Array[Color] = [
	Color8(38, 42, 54), Color8(86, 90, 98), Color8(136, 136, 136), Color8(154, 141, 56),
	Color8(74, 163, 156), Color8(150, 40, 40), Color8(190, 190, 182),
	Color8(170, 166, 156), Color8(140, 150, 170),
]

const COLOR_B: Array[Color] = [
	Color8(38, 42, 54), Color8(86, 90, 98), Color8(136, 136, 136), Color8(154, 141, 56),
	Color8(74, 163, 156), Color8(150, 40, 40), Color8(120, 120, 114),
	Color8(104, 100, 96), Color8(90, 96, 120),
]

const SURF_WALL_INDEX := 0
const SURF_CONCRETE_INDEX := 1

const PROP_EXIT_COLOR := Color8(60, 200, 110)
const PROP_LOCKER_COLOR := Color8(70, 60, 90)
const PROP_LOCKER_BORDER := Color8(40, 34, 52)
const PROP_JUNCTION_COLOR := Color8(200, 180, 40)
const PROP_JUNCTION_SPENT_COLOR := Color8(90, 84, 40)

const CAMERA_COLORS := {
	"cam_a": Color8(90, 200, 255),
	"cam_b": Color8(255, 120, 220),
	"cam_c": Color8(255, 220, 90),
}


static func index_of(surface_id: StringName) -> int:
	return IDS.find(surface_id)


## Colour of surface `surface` at raster coordinate (rx, ry).
static func color_at(surface: int, rx: int, ry: int) -> Color:
	match PATTERNS[surface]:
		Pattern.CHECKER:
			return COLOR_A[surface] if (((rx >> 1) + (ry >> 1)) & 1) == 0 else COLOR_B[surface]
		Pattern.HASH:
			var h: int = ((rx * 73856093) ^ (ry * 19349663)) & 0xFFFFFFFF
			h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
			h = h ^ (h >> 13)
			return COLOR_A[surface] if (h & 0xFFFF) < 32768 else COLOR_B[surface]
		Pattern.STRIPES:
			return COLOR_A[surface] if ((ry >> 2) & 1) == 0 else COLOR_B[surface]
	return COLOR_A[surface]


## BT.601 full-range luma on a 0-255 scale.
static func luma(c: Color) -> float:
	return 255.0 * (0.299 * c.r + 0.587 * c.g + 0.114 * c.b)


## BT.601 full-range Cr on a 0-255 scale.
static func cr(c: Color) -> float:
	return 128.0 + 255.0 * (0.5 * c.r - 0.418688 * c.g - 0.081312 * c.b)


## BT.601 full-range Cb on a 0-255 scale.
static func cb(c: Color) -> float:
	return 128.0 + 255.0 * (-0.168736 * c.r - 0.331264 * c.g + 0.5 * c.b)
