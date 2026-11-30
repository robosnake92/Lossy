class_name VerdictCases
extends RefCounted
## Reference cases for the verdict matrix: a player patch placed on a uniform
## 32x32 raster background and scored by a real CodecFeed.

enum Where { INSIDE, CORNER, EDGE }

const LOW := 15
const MID := 45
const HIGH := 85
const DIAGNOSTIC := 100

## Rows M1-M10: surface legend char, crouched, position, qualities (low, mid, high),
## the expected verdict per quality (true = seen) and whether the row is mandatory.
const CASES: Array[Dictionary] = [
	{"id": "M1", "surface": "g", "crouch": true, "where": Where.INSIDE, "qualities": [LOW, MID, HIGH], "seen": [false, false, false], "mandatory": true},
	{"id": "M2", "surface": "g", "crouch": false, "where": Where.INSIDE, "qualities": [LOW, MID, HIGH], "seen": [true, true, true], "mandatory": true},
	{"id": "M3", "surface": "r", "crouch": true, "where": Where.CORNER, "qualities": [LOW, MID, HIGH], "seen": [true, true, true], "mandatory": true},
	{"id": "M4", "surface": ".", "crouch": false, "where": Where.INSIDE, "qualities": [LOW, MID, HIGH], "seen": [true, true, true], "mandatory": true},
	{"id": "M5", "surface": "t", "crouch": true, "where": Where.INSIDE, "qualities": [LOW, MID, HIGH], "seen": [false, false, true], "mandatory": false},
	{"id": "M6", "surface": "t", "crouch": true, "where": Where.CORNER, "qualities": [LOW, MID, HIGH], "seen": [false, false, false], "mandatory": false},
	{"id": "M7", "surface": "t", "crouch": false, "where": Where.CORNER, "qualities": [LOW, MID, HIGH], "seen": [false, true, true], "mandatory": false},
	{"id": "M8", "surface": "o", "crouch": false, "where": Where.INSIDE, "qualities": [LOW, MID, HIGH], "seen": [true, false, false], "mandatory": false},
	{"id": "M9", "surface": "t", "crouch": true, "where": Where.EDGE, "qualities": [LOW, MID, HIGH], "seen": [false, false, true], "mandatory": false},
	{"id": "M10", "surface": "g", "crouch": true, "where": Where.CORNER, "qualities": [DIAGNOSTIC, DIAGNOSTIC, DIAGNOSTIC], "seen": [true, true, true], "mandatory": true},
]


## A camera over a 4x4-tile (32x32 raster) room of one surface.
static func make_feed(surface: String, quality: int, balance: Balance = null) -> CodecFeed:
	var bal := balance if balance != null else Balance.new()
	var interior := surface.repeat(4)
	var rows := ["######", "#" + interior + "#", "#" + interior + "#", "#" + interior + "#",
			"#" + interior + "#", "######"]
	var def := FloorLoader.parse_dict({
		"id": "verdict", "rows": rows,
		"cameras": [{"id": "cam_a", "rect": [1, 1, 4, 4], "quality": quality}],
	})
	return CodecFeed.new(def.cameras[0], FloorGrid.from_def(def), bal)


## The player's patch in camera-local raster coordinates.
static func patch(crouched: bool, where: Where) -> Rect2i:
	var size := 3 if crouched else 5
	match where:
		Where.INSIDE:
			return Rect2i(17 if not crouched else 18, 17 if not crouched else 18, size, size)
		Where.CORNER:
			return Rect2i(14 if not crouched else 15, 14 if not crouched else 15, size, size)
	return Rect2i(15, 18, size, size)


## Feed after one update with the patch placed; read signal_value and block_scores.
static func score(feed: CodecFeed, local_patch: Rect2i) -> float:
	feed.update(Rect2i(local_patch.position + feed.origin, local_patch.size), true)
	return feed.signal_value
