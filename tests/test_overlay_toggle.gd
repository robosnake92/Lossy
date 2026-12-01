extends "res://tests/test_case.gd"
## The overlay toggle and its per-floor default.


func run() -> void:
	var view := ViewSettings.new()
	check(view.overlay_on, "the overlay starts on")
	view.toggle_overlay()
	check(not view.overlay_on, "toggle turns the overlay off")
	view.toggle_overlay()
	check(view.overlay_on, "toggle turns the overlay back on")
	view.overlay_default = false
	view.reset_overlay()
	check(not view.overlay_on, "reset takes the default from settings (off)")
	view.toggle_overlay()
	view.overlay_default = true
	view.reset_overlay()
	check(view.overlay_on, "reset takes the default from settings (on)")
