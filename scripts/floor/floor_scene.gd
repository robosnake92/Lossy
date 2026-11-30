extends Node2D
## Owns the FloorSim, turns input into SimInput and steps the sim at the physics rate.

const VIEW_AREA := Rect2(16, 80, 768, 512)

var sim: FloorSim
var _view: WorldView


func _ready() -> void:
	_view = WorldView.new()
	add_child(_view)
	_build_sim()


func _build_sim() -> void:
	var def := FloorLoader.load_floor(GameFlow.current_floor_id)
	for error in def.errors:
		push_error("%s: %s" % [def.id, error])
	sim = FloorSim.new(def, GameFlow.balance)
	_view.setup(sim)
	var size := Vector2(def.width, def.height) * FloorGrid.TILE
	_view.position = VIEW_AREA.position + (VIEW_AREA.size - size) * 0.5


func _physics_process(_delta: float) -> void:
	var input := _read_input()
	if input.restart:
		_build_sim()
		return
	sim.step(input)


func _read_input() -> SimInput:
	var input := SimInput.new()
	input.move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	input.crouch = Input.is_action_pressed("crouch")
	input.interact_held = Input.is_action_pressed("interact")
	input.interact_pressed = Input.is_action_just_pressed("interact")
	input.restart = Input.is_action_just_pressed("restart")
	return input
