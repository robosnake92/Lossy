extends Node
## Scene changes, progress, settings and the shared balance resource.

const BALANCE_PATH := "res://data/balance.tres"
const DEFAULT_FLOOR := "floor_00_test"
const SETUP_SETTLE_TICKS := 12
const FLOOR_SCENE := "res://scenes/floor.tscn"
const TITLE_SCENE := "res://scenes/main.tscn"
const SELECT_SCENE := "res://scenes/floor_select.tscn"
const SETTINGS_SCENE := "res://scenes/settings.tscn"
const END_SCENE := "res://scenes/end_card.tscn"
const PROGRESS_PATH := "user://progress.cfg"
const SETTINGS_PATH := "user://settings.cfg"
const FLOOR_ORDER: Array[String] = [
	"floor_01_lobby", "floor_02_corridor", "floor_03_mosaic", "floor_04_archive",
	"floor_05_server", "floor_06_twin_feeds", "floor_07_vault", "floor_08_uplink",
]

var balance: Balance = load(BALANCE_PATH)
var view: ViewSettings = ViewSettings.new()
var current_floor_id: String = DEFAULT_FLOOR
var master_volume_db: float = 0.0
var fullscreen: bool = false
## Floors cleared so far, in clear order without duplicates.
var cleared: Array[String] = []
## Files progress and settings are written to; tests point them at scratch files.
var progress_path: String = PROGRESS_PATH
var settings_path: String = SETTINGS_PATH
## When false, progress and settings changes stay in memory (capture runs).
var persist: bool = true
## Capture runs place the player before the shot: `pos` (world px), `crouch`, `hide`,
## `quality` (replaces every camera's quality), `hold` (seconds of holding interact),
## `wait` (seconds idle afterwards), `bot` ("solver" or "straight") with `at` (sim
## seconds to fast-forward), and `pause` (open the pause menu).
var capture_setup: Dictionary = {}


func _ready() -> void:
	load_progress()
	load_settings()
	apply_settings()


func start_floor(floor_id: String) -> void:
	current_floor_id = floor_id
	view.reset_overlay()
	get_tree().change_scene_to_file(FLOOR_SCENE)


## The floor after `floor_id` in play order that has a floor file, or "".
func next_floor_id(floor_id: String) -> String:
	var at := FLOOR_ORDER.find(floor_id)
	if at < 0 or at + 1 >= FLOOR_ORDER.size():
		return ""
	var next := FLOOR_ORDER[at + 1]
	return next if FileAccess.file_exists("%s/%s.json" % [FloorLoader.FLOORS_DIR, next]) else ""


func is_last_floor(floor_id: String) -> bool:
	return FLOOR_ORDER.find(floor_id) == FLOOR_ORDER.size() - 1


## A floor is playable when it is the first, or the floor before it has been cleared.
func is_unlocked(floor_id: String) -> bool:
	var at := FLOOR_ORDER.find(floor_id)
	return at == 0 or (at > 0 and cleared.has(FLOOR_ORDER[at - 1]))


func is_cleared(floor_id: String) -> bool:
	return cleared.has(floor_id)


## The first floor not yet cleared, or the last floor once everything is cleared.
func first_uncleared_floor() -> String:
	for floor_id in FLOOR_ORDER:
		if not cleared.has(floor_id):
			return floor_id
	return FLOOR_ORDER[FLOOR_ORDER.size() - 1]


func mark_cleared(floor_id: String) -> void:
	if FLOOR_ORDER.has(floor_id) and not cleared.has(floor_id):
		cleared.append(floor_id)
		save_progress()


func open_title() -> void:
	_change_scene(TITLE_SCENE)


func open_floor_select() -> void:
	_change_scene(SELECT_SCENE)


func open_settings() -> void:
	_change_scene(SETTINGS_SCENE)


func open_end_card() -> void:
	_change_scene(END_SCENE)


func quit_to_title() -> void:
	open_title()


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


func set_master_volume_db(value: float) -> void:
	master_volume_db = value
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), value)
	save_settings()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	save_settings()


func set_overlay_default(on: bool) -> void:
	view.overlay_default = on
	save_settings()


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), master_volume_db)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func save_progress() -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	file.set_value("progress", "cleared", cleared)
	file.save(progress_path)


func load_progress() -> void:
	cleared.clear()
	var file := ConfigFile.new()
	if file.load(progress_path) != OK:
		return
	for entry in file.get_value("progress", "cleared", []):
		var floor_id := String(entry)
		if FLOOR_ORDER.has(floor_id) and not cleared.has(floor_id):
			cleared.append(floor_id)


func save_settings() -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	file.set_value("settings", "overlay_default", view.overlay_default)
	file.set_value("settings", "master_volume_db", master_volume_db)
	file.set_value("settings", "fullscreen", fullscreen)
	file.save(settings_path)


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(settings_path) != OK:
		return
	view.overlay_default = bool(file.get_value("settings", "overlay_default", true))
	view.overlay_on = view.overlay_default
	master_volume_db = clampf(float(file.get_value("settings", "master_volume_db", 0.0)), -40.0, 0.0)
	fullscreen = bool(file.get_value("settings", "fullscreen", false))


## Moves a fresh sim's player to the capture setup's position and posture, then steps it
## until the codec has seen the new frame.
func apply_capture_setup(sim: FloorSim) -> void:
	if capture_setup.is_empty():
		return
	if String(capture_setup.get("bot", "")) != "":
		_run_capture_bot(sim)
		return
	sim.pos = capture_setup.get("pos", sim.pos)
	if capture_setup.has("quality"):
		for feed in sim.feeds:
			feed.rebuild_background(capture_setup["quality"])
	var input := SimInput.new()
	input.crouch = capture_setup.get("crouch", false)
	if capture_setup.get("hide", false):
		input.interact_pressed = true
	sim.step(input)
	input.interact_pressed = false
	for i in SETUP_SETTLE_TICKS:
		sim.step(input)
	input.interact_held = capture_setup.get("hold", 0.0) > 0.0
	for i in roundi(capture_setup.get("hold", 0.0) * 60.0):
		sim.step(input)
	input.interact_held = false
	for i in roundi(capture_setup.get("wait", 0.0) * 60.0):
		sim.step(input)


## Plays the sim forward with a bot until `at` seconds or the floor's outcome.
func _run_capture_bot(sim: FloorSim) -> void:
	var kind := String(capture_setup["bot"])
	var solver := SolverBot.new(sim.def.solver_route)
	var straight := StraightBot.new(sim.grid)
	var limit := roundi(float(capture_setup.get("at", 600.0)) * 60.0)
	while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < limit:
		sim.step(solver.next_input(sim) if kind == "solver" else straight.next_input(sim))
