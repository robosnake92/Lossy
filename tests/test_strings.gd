extends "res://tests/test_case.gd"
## Player-facing strings: hint lines fit the strip and every floor has some.

const MAX_HINT_LENGTH := 70


func run() -> void:
	for floor_id in GameFlow.FLOOR_ORDER:
		var hints := Strings.hints_for(floor_id)
		check(Strings.HINTS.has(floor_id), "%s has authored hint lines" % floor_id)
		check(hints.size() >= 1 and hints.size() <= 2, "%s has one or two hint lines" % floor_id)
		for line in hints:
			check(line.length() <= MAX_HINT_LENGTH, "%s hint is %d characters: %s" % [floor_id, line.length(), line])
		check(Strings.FLOOR_NAMES.has(floor_id), "%s has a display name" % floor_id)
	check(Strings.HINT_CONTROLS.length() <= MAX_HINT_LENGTH, "the controls hint fits the strip")
	for line in Strings.END_CARD_LINES:
		check(line.length() <= 80, "end card lines stay short: " + line)
