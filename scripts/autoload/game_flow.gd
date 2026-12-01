extends Node
## Scene changes and the shared balance resource.

const BALANCE_PATH := "res://data/balance.tres"
const FLOOR_SCENE := "res://scenes/floor.tscn"
const DEFAULT_FLOOR := "floor_00_test"
const SETUP_SETTLE_TICKS := 12

var balance: Balance = load(BALANCE_PATH)
var view: ViewSettings = ViewSettings.new()
var current_floor_id: String = DEFAULT_FLOOR
## Capture runs place the player before the shot: `pos` (world px), `crouch`, `hide`,
## and `quality` (replaces every camera's quality).
var capture_setup: Dictionary = {}


func start_floor(floor_id: String) -> void:
	current_floor_id = floor_id
	view.reset_overlay()
	get_tree().change_scene_to_file(FLOOR_SCENE)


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
