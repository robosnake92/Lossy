extends "res://tests/test_case.gd"
## Raising the player's contrast against the background never lowers a block score
## by more than the quantization tolerance. Patches fall anywhere on the raster, so
## many straddle tile and block edges; the tiles a patch touches share one surface so
## that contrast is a single axis.

const FLAT_SURFACES := ["g", "o", "t", "r", "."]
const QUALITIES := [15, 45, 85]
const CONTRASTS := [0.25, 0.5, 1.0]
const TOLERANCE := 0.5


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var base_balance := Balance.new()
	for case_index in 80:
		var tiles: Array[String] = []
		for i in 16:
			tiles.append(FLAT_SURFACES[rng.randi() % FLAT_SURFACES.size()])
		var size := rng.randi_range(3, 5)
		var patch := Rect2i(rng.randi_range(0, 32 - size), rng.randi_range(0, 32 - size), size, size)
		var tile := ((patch.position.y + size / 2) / 8) * 4 + (patch.position.x + size / 2) / 8
		for y in range(patch.position.y / 8, (patch.end.y - 1) / 8 + 1):
			for x in range(patch.position.x / 8, (patch.end.x - 1) / 8 + 1):
				tiles[y * 4 + x] = tiles[tile]
		var background := _tile_color(tiles[tile])
		for quality in QUALITIES:
			var scores: Array[float] = []
			for contrast in CONTRASTS:
				var balance := Balance.new()
				balance.player_rgb = background.lerp(base_balance.player_rgb, contrast)
				scores.append(VerdictCases.score(_feed(tiles, quality, balance), patch))
			for i in 2:
				check(scores[i + 1] >= scores[i] - TOLERANCE,
						"case %d q%d: contrast %s scores %.2f but %s scores %.2f" % [
						case_index, quality, CONTRASTS[i], scores[i], CONTRASTS[i + 1], scores[i + 1]])


func _tile_color(surface: String) -> Color:
	return Surfaces.COLOR_A[Surfaces.LEGEND[surface]]


func _feed(tiles: Array[String], quality: int, balance: Balance) -> CodecFeed:
	var rows: Array[String] = ["######"]
	for y in 4:
		rows.append("#" + "".join(tiles.slice(y * 4, y * 4 + 4)) + "#")
	rows.append("######")
	var def := FloorLoader.parse_dict({
		"id": "mono", "rows": rows,
		"cameras": [{"id": "cam_a", "rect": [1, 1, 4, 4], "quality": quality}],
	})
	return CodecFeed.new(def.cameras[0], FloorGrid.from_def(def), balance)
