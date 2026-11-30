extends "res://tests/test_case.gd"
## Catalog colours, luma values and the twin bounds.

const PLAYER := Color8(214, 110, 64)


func run() -> void:
	var player_y := Surfaces.luma(PLAYER)
	check_near(player_y, 135.9, 0.1, "player luma")
	check_near(Surfaces.cb(PLAYER), 87.5, 0.2, "player Cb")
	check_near(Surfaces.cr(PLAYER), 183.7, 0.2, "player Cr")

	var expected_y := {
		Surfaces.WALL: 42.0,
		Surfaces.CONCRETE: 90.0,
		Surfaces.RUG_GREY: 136.0,
		Surfaces.CARPET_RED: 73.0,
	}
	for id in expected_y:
		var color := Surfaces.color_at(Surfaces.index_of(id), 0, 0)
		check_near(Surfaces.luma(color), expected_y[id], 0.6, "%s luma" % id)

	for id in [Surfaces.RUG_GREY, Surfaces.RUG_OLIVE, Surfaces.TILE_TEAL]:
		var color := Surfaces.color_at(Surfaces.index_of(id), 3, 3)
		check(absf(Surfaces.luma(color) - player_y) <= 2.5, "%s is a luma twin" % id)

	var red := Surfaces.color_at(Surfaces.index_of(Surfaces.CARPET_RED), 0, 0)
	check(absf(Surfaces.cr(red) - Surfaces.cr(PLAYER)) <= 5.0, "carpet_red is a hue twin (Cr)")
	check(absf(Surfaces.luma(red) - player_y) >= 40.0, "carpet_red is far from the player's luma")

	_check_patterns()
	check_eq(Surfaces.IDS.size(), 9, "nine surfaces")
	for ch in Surfaces.LEGEND:
		check(Surfaces.LEGEND[ch] < Surfaces.IDS.size(), "legend '%s' maps to a surface" % ch)


func _check_patterns() -> void:
	var checker := Surfaces.index_of(Surfaces.TILE_CHECKER)
	check_eq(Surfaces.color_at(checker, 0, 0), Color8(190, 190, 182), "checker origin cell is A")
	check_eq(Surfaces.color_at(checker, 1, 1), Color8(190, 190, 182), "checker 2x2 cell holds colour")
	check_eq(Surfaces.color_at(checker, 2, 0), Color8(120, 120, 114), "checker alternates")
	check_eq(Surfaces.color_at(checker, 2, 2), Color8(190, 190, 182), "checker diagonal matches")

	var stripes := Surfaces.index_of(Surfaces.STRIPE_BLUE)
	check_eq(Surfaces.color_at(stripes, 9, 0), Color8(140, 150, 170), "stripe rows 0-3 are A")
	check_eq(Surfaces.color_at(stripes, 9, 4), Color8(90, 96, 120), "stripe rows 4-7 are B")

	var terrazzo := Surfaces.index_of(Surfaces.TERRAZZO)
	var h := ((5 * 73856093) ^ (9 * 19349663)) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	var want := Color8(170, 166, 156) if (h & 0xFFFF) < 32768 else Color8(104, 100, 96)
	check_eq(Surfaces.color_at(terrazzo, 5, 9), want, "terrazzo hash")
	var a_count := 0
	for ry in 32:
		for rx in 32:
			if Surfaces.color_at(terrazzo, rx, ry) == Color8(170, 166, 156):
				a_count += 1
	check(a_count > 400 and a_count < 624, "terrazzo is roughly half and half")
