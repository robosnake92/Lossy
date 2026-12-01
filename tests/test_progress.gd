extends "res://tests/test_case.gd"
## Linear unlock, and progress and settings round trips through scratch files.

const PROGRESS := "user://test_progress.cfg"
const SETTINGS := "user://test_settings.cfg"


func run() -> void:
	var saved_cleared := GameFlow.cleared.duplicate()
	var saved_volume := GameFlow.master_volume_db
	var saved_overlay := GameFlow.view.overlay_default
	var saved_fullscreen := GameFlow.fullscreen
	GameFlow.progress_path = PROGRESS
	GameFlow.settings_path = SETTINGS
	_erase()
	_check_unlock_chain()
	_check_progress_round_trip()
	_check_settings_round_trip()
	_check_bad_files()
	_erase()
	GameFlow.progress_path = GameFlow.PROGRESS_PATH
	GameFlow.settings_path = GameFlow.SETTINGS_PATH
	GameFlow.cleared.assign(saved_cleared)
	GameFlow.master_volume_db = saved_volume
	GameFlow.view.overlay_default = saved_overlay
	GameFlow.fullscreen = saved_fullscreen
	GameFlow.apply_settings()


func _erase() -> void:
	for path in [PROGRESS, SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check_unlock_chain() -> void:
	GameFlow.cleared.clear()
	check(GameFlow.is_unlocked("floor_01_lobby"), "the first floor is always unlocked")
	check(not GameFlow.is_unlocked("floor_02_corridor"), "floor 2 starts locked")
	check_eq(GameFlow.first_uncleared_floor(), "floor_01_lobby", "a fresh game continues at floor 1")
	GameFlow.mark_cleared("floor_01_lobby")
	check(GameFlow.is_unlocked("floor_02_corridor"), "clearing floor 1 unlocks floor 2")
	check(not GameFlow.is_unlocked("floor_03_mosaic"), "clearing floor 1 does not unlock floor 3")
	check_eq(GameFlow.first_uncleared_floor(), "floor_02_corridor", "Continue goes to the first uncleared floor")
	GameFlow.mark_cleared("floor_01_lobby")
	check_eq(GameFlow.cleared.size(), 1, "clearing a floor twice records it once")
	GameFlow.mark_cleared("floor_00_test")
	check_eq(GameFlow.cleared.size(), 1, "the test fixture is never recorded")
	for floor_id in GameFlow.FLOOR_ORDER:
		GameFlow.mark_cleared(floor_id)
	check_eq(GameFlow.first_uncleared_floor(), "floor_08_uplink", "with everything cleared Continue offers the last floor")
	check(not GameFlow.is_unlocked("floor_00_test"), "the test fixture is not part of the unlock chain")


func _check_progress_round_trip() -> void:
	GameFlow.cleared.assign(["floor_01_lobby", "floor_02_corridor"])
	GameFlow.save_progress()
	GameFlow.cleared.clear()
	GameFlow.load_progress()
	check_eq(GameFlow.cleared, ["floor_01_lobby", "floor_02_corridor"] as Array[String], "progress survives a save and load")
	check(GameFlow.is_unlocked("floor_03_mosaic"), "unlocks follow the loaded progress")


func _check_settings_round_trip() -> void:
	GameFlow.view.overlay_default = false
	GameFlow.master_volume_db = -12.0
	GameFlow.fullscreen = false
	GameFlow.save_settings()
	GameFlow.view.overlay_default = true
	GameFlow.master_volume_db = 0.0
	GameFlow.load_settings()
	check_eq(GameFlow.view.overlay_default, false, "the overlay default survives a save and load")
	check_near(GameFlow.master_volume_db, -12.0, 0.001, "the master volume survives a save and load")
	check_eq(GameFlow.fullscreen, false, "fullscreen survives a save and load")
	check_eq(GameFlow.view.overlay_on, false, "loading settings applies the overlay default")


func _check_bad_files() -> void:
	var file := FileAccess.open(PROGRESS, FileAccess.WRITE)
	file.store_string("[progress]\ncleared=[\"floor_99_nope\", \"floor_01_lobby\", \"floor_01_lobby\"]\n")
	file.close()
	GameFlow.load_progress()
	check_eq(GameFlow.cleared, ["floor_01_lobby"] as Array[String], "unknown and duplicate floors in a progress file are dropped")
	file = FileAccess.open(SETTINGS, FileAccess.WRITE)
	file.store_string("[settings]\nmaster_volume_db=-900.0\n")
	file.close()
	GameFlow.load_settings()
	check_near(GameFlow.master_volume_db, -40.0, 0.001, "an out-of-range volume is clamped")
	GameFlow.view.overlay_default = true
