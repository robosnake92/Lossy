extends Node
## Scene changes and the shared balance resource.

const BALANCE_PATH := "res://data/balance.tres"
const FLOOR_SCENE := "res://scenes/floor.tscn"
const DEFAULT_FLOOR := "floor_00_test"
const SETUP_SETTLE_TICKS := 12
const TITLE_SCENE := "res://scenes/main.tscn"
const FLOOR_ORDER: Array[String] = [
	"floor_01_lobby", "floor_02_corridor", "floor_03_mosaic", "floor_04_archive",
	"floor_05_server", "floor_06_twin_feeds", "floor_07_vault", "floor_08_uplink",
]

var balance: Balance = load(BALANCE_PATH)
var view: ViewSettings = ViewSettings.new()
var current_floor_id: String = DEFAULT_FLOOR
var master_volume_db: float = 0.0
var fullscreen: bool = false
## Capture runs place the player before the shot: `pos` (world px), `crouch`, `hide`,
## `quality` (replaces every camera's quality), `hold` (seconds of holding interact) and
## `wait` (seconds idle afterwards), and `pause` (open the pause menu).
var capture_setup: Dictionary = {}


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


func open_floor_select() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)


func quit_to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)


func set_master_volume_db(value: float) -> void:
	master_volume_db = value
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), value)


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


## Moves a fresh sim's player to the capture setup's position and posture, then steps it
## until the codec has seen the new frame.
func apply_capture_setup(sim: FloorSim) -> void:
	if capture_setup.is_empty():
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
