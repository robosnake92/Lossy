extends "res://tests/test_case.gd"
## Result screen and settings menu build from sim state and drive GameFlow settings.


func run() -> void:
	_check_result_screens()
	_check_settings_menu()
	_check_next_floor()
	_check_title_and_select()


func _buttons(root: Node) -> PackedStringArray:
	var texts := PackedStringArray()
	for child in root.find_children("*", "Button", true, false):
		texts.append((child as Button).text)
	return texts


func _check_result_screens() -> void:
	var cleared := FloorSim.new(FloorLoader.load_floor("floor_00_test"), Balance.new())
	cleared.pos = FloorGrid.tile_center(cleared.grid.exit_tile)
	cleared.step(SimInput.new())
	var screen := ResultScreen.new(cleared, true)
	check_eq(_buttons(screen), PackedStringArray([Strings.UI_NEXT, Strings.UI_RETRY, Strings.UI_FLOOR_SELECT]),
			"a clear offers Next, Retry and Floor select")
	screen.free()
	screen = ResultScreen.new(cleared, false)
	check_eq(_buttons(screen), PackedStringArray([Strings.UI_RETRY, Strings.UI_FLOOR_SELECT]),
			"the last floor offers no Next")
	screen.free()

	var failed := FloorSim.new(FloorLoader.load_floor("floor_04_archive"), Balance.new())
	failed.pos = failed.guards[0].pos
	failed.step(SimInput.new())
	check_eq(failed.outcome, FloorSim.Outcome.FAILED_CAUGHT, "setup: the player is caught on a guard")
	check(failed.failure != null and failed.failure.frame_size.x > 0, "a catch inside a camera keeps that camera's frame")
	screen = ResultScreen.new(failed, true)
	check_eq(_buttons(screen), PackedStringArray([Strings.UI_RETRY, Strings.UI_FLOOR_SELECT]),
			"a failure offers Retry and Floor select")
	screen.free()

	var unseen := FloorSim.new(FloorLoader.load_floor("floor_04_archive"), Balance.new())
	unseen.pos = unseen.guards[0].pos + Vector2(-600.0, 0.0)
	unseen.guards[0].pos = unseen.pos
	unseen.step(SimInput.new())
	check_eq(unseen.outcome, FloorSim.Outcome.FAILED_CAUGHT, "setup: caught outside every camera")
	check_eq(unseen.failure.frame_size, Vector2i.ZERO, "a catch outside every camera has no frame")
	ResultScreen.new(unseen, false).free()


func _check_settings_menu() -> void:
	var before := GameFlow.view.overlay_default
	var saved_path := GameFlow.settings_path
	GameFlow.settings_path = "user://test_screens_settings.cfg"
	var menu := SettingsMenu.new()
	var toggles := menu.find_children("*", "CheckButton", true, false)
	check_eq(toggles.size(), 2, "settings has overlay and fullscreen toggles")
	(toggles[0] as CheckButton).button_pressed = not before
	check_eq(GameFlow.view.overlay_default, not before, "the overlay toggle writes the overlay default")
	GameFlow.view.overlay_default = before
	menu.free()
	GameFlow.settings_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_screens_settings.cfg"))


func _check_next_floor() -> void:
	check_eq(GameFlow.next_floor_id("floor_08_uplink"), "", "no floor follows the last one")
	check_eq(GameFlow.next_floor_id("floor_00_test"), "", "the test fixture has no next floor")
	check_eq(GameFlow.next_floor_id("floor_03_mosaic"), "" if not FileAccess.file_exists("res://data/floors/floor_04_archive.json") else "floor_04_archive",
			"the next floor is the one after it when its file exists")


func _check_title_and_select() -> void:
	var saved := GameFlow.cleared.duplicate()
	GameFlow.persist = false
	GameFlow.cleared.clear()
	var title: Control = load("res://scripts/ui/title_screen.gd").new()
	title._ready()
	check_eq(_buttons(title), PackedStringArray([Strings.UI_START, Strings.UI_FLOOR_SELECT, Strings.UI_SETTINGS, Strings.UI_QUIT]),
			"a fresh game's title offers Start, Floor select, Settings and Quit")
	title.free()
	GameFlow.cleared.append("floor_01_lobby")
	title = load("res://scripts/ui/title_screen.gd").new()
	title._ready()
	check_eq(_buttons(title)[0], Strings.UI_CONTINUE, "a game with progress offers Continue first")
	title.free()
	var select: Control = load("res://scripts/ui/floor_select.gd").new()
	select._ready()
	var buttons := select.find_children("*", "Button", true, false)
	var enabled := 0
	for button in buttons:
		if not (button as Button).disabled:
			enabled += 1
	check_eq(buttons.size(), GameFlow.FLOOR_ORDER.size() + 1, "floor select lists every floor plus Back")
	check_eq(enabled, 3, "with one floor cleared, floors 1 and 2 and Back are enabled")
	select.free()
	var logo := LogoImage.build()
	check_eq(logo.get_size(), LogoImage.SIZE, "the logo image has the documented raster size")
	GameFlow.cleared.assign(saved)
	GameFlow.persist = true
