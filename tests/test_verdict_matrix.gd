extends "res://tests/test_case.gd"
## Verdict matrix rows M1-M10, each at three qualities.


func run() -> void:
	for row in VerdictCases.CASES:
		for i in 3:
			var quality: int = row.qualities[i]
			var feed := VerdictCases.make_feed(row.surface, quality)
			var value := VerdictCases.score(feed, VerdictCases.patch(row.crouch, row.where))
			var want: bool = row.seen[i]
			check((value >= feed.threshold()) == want, "%s q%d scores %.2f, want %s" % [
				row.id, quality, value, "SEEN" if want else "HIDDEN"])
	_check_diagnostic_sees_everything()


## At the diagnostic quality every surface, posture and position is seen,
## including a crouched player on a block corner.
func _check_diagnostic_sees_everything() -> void:
	for surface in ["g", "t", "o", ".", "r"]:
		for crouch in [true, false]:
			for where in [VerdictCases.Where.INSIDE, VerdictCases.Where.CORNER, VerdictCases.Where.EDGE]:
				var feed := VerdictCases.make_feed(surface, VerdictCases.DIAGNOSTIC)
				var value := VerdictCases.score(feed, VerdictCases.patch(crouch, where))
				check(value >= feed.threshold(), "diagnostic: '%s' crouch=%s where=%d scores %.2f, want SEEN" % [
					surface, crouch, where, value])
