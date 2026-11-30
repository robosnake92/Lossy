extends "res://tests/test_case.gd"
## The vetting brief's checks: a 4x4 raster patch inside one luma block.

const INSIDE := Rect2i(18, 18, 4, 4)
const CORNER := Rect2i(14, 14, 4, 4)


func run() -> void:
	var balance := Balance.new()
	var limit := 0.25 * balance.detect_threshold
	var olive := VerdictCases.score(VerdictCases.make_feed("o", 15), INSIDE)
	check(olive < limit, "olive rug at q15 scores %.2f, want < %.2f" % [olive, limit])
	var grey := VerdictCases.score(VerdictCases.make_feed("g", 10), INSIDE)
	check(grey < limit, "grey rug at q10 scores %.2f, want < %.2f" % [grey, limit])
	var concrete_inside := VerdictCases.score(VerdictCases.make_feed(".", 15), INSIDE)
	check(concrete_inside >= balance.detect_threshold, "concrete at q15 is seen (%.2f)" % concrete_inside)
	var concrete_corner := VerdictCases.score(VerdictCases.make_feed(".", 15), CORNER)
	var gap := absf(concrete_inside - concrete_corner) / maxf(concrete_inside, concrete_corner)
	check(gap >= 0.25, "block position changes the concrete score by %.0f%% (%.2f inside, %.2f corner)"
			% [gap * 100.0, concrete_inside, concrete_corner])
	check(concrete_corner < concrete_inside, "the corner scores lower than the block centre")
