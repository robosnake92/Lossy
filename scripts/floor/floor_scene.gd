extends Node2D
## Owns the FloorSim, turns input into SimInput and steps the sim at the physics rate.

const VIEW_AREA := Rect2(16, 80, 768, 512)
const MONITOR_X := 800.0
const MONITOR_Y := 80.0
const MONITOR_STEP := 200.0

var sim: FloorSim
var monitors: Array[MonitorPanel] = []

var _view: WorldView
var _hud: Hud
var _pause: PauseMenu
var _result: ResultScreen
var _seen_detections: int = -1


func _ready() -> void:
	_hud = Hud.new()
	add_child(_hud)
	_view = WorldView.new()
	add_child(_view)
	_pause = PauseMenu.new()
	_pause.restart_requested.connect(_build_sim)
	add_child(_pause)
	_build_sim()
	Sfx.floor_started()
	if GameFlow.capture_setup.get("pause", false):
		_pause.open()


func _build_sim() -> void:
	if _result != null:
		_result.queue_free()
		_result = null
	for monitor in monitors:
		monitor.queue_free()
	monitors.clear()
	var def := FloorLoader.load_floor(GameFlow.current_floor_id)
	for error in def.errors:
		push_error("%s: %s" % [def.id, error])
	sim = FloorSim.new(def, GameFlow.balance)
	_view.setup(sim)
	_hud.setup(sim, Strings.hints_for(def.id))
	var size := Vector2(def.width, def.height) * FloorGrid.TILE
	_view.position = VIEW_AREA.position + (VIEW_AREA.size - size) * 0.5
	for i in sim.feeds.size():
		var monitor := MonitorPanel.new(sim.feeds[i])
		monitor.position = Vector2(MONITOR_X, MONITOR_Y + MONITOR_STEP * i)
		add_child(monitor)
		monitors.append(monitor)
	_seen_detections = -1
	_sync_views()
	GameFlow.apply_capture_setup(sim)
	_sync_views()
	_show_result_if_finished()


func _physics_process(_delta: float) -> void:
	if not GameFlow.capture_setup.is_empty():
		return
	var input := _read_input()
	if input.restart:
		_build_sim()
		return
	var events := sim.step(input)
	Sfx.play_events(events)
	for event in events:
		if event.type == SimEvent.Type.ALERT:
			_monitor_for(event.camera_id).flash_alert()
	_sync_views()
	_show_result_if_finished()


func _exit_tree() -> void:
	Sfx.floor_ended()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and sim.outcome == FloorSim.Outcome.RUNNING:
		get_viewport().set_input_as_handled()
		_pause.open()


## Freezes the failing monitor and opens the result screen the first time the floor ends.
func _show_result_if_finished() -> void:
	if sim.outcome == FloorSim.Outcome.RUNNING or _result != null:
		return
	if sim.failure != null and sim.failure.camera_id != "":
		_monitor_for(sim.failure.camera_id).show_failure(sim.failure.block)
	if sim.outcome == FloorSim.Outcome.CLEARED and GameFlow.capture_setup.is_empty():
		GameFlow.mark_cleared(sim.def.id)
	var next_id := GameFlow.next_floor_id(sim.def.id)
	var ends_game := GameFlow.is_last_floor(sim.def.id)
	_result = ResultScreen.new(sim, next_id != "", ends_game)
	_result.retry_requested.connect(_build_sim)
	if ends_game:
		_result.next_requested.connect(GameFlow.open_end_card)
	else:
		_result.next_requested.connect(GameFlow.start_floor.bind(next_id))
	_result.floor_select_requested.connect(GameFlow.open_floor_select)
	add_child(_result)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_overlay"):
		GameFlow.view.toggle_overlay()
	for monitor in monitors:
		monitor.overlay_on = GameFlow.view.overlay_on
	_view.overlay_on = GameFlow.view.overlay_on


## Refreshes monitors and the floor overlay after a detection pass.
func _sync_views() -> void:
	if sim.detections == _seen_detections:
		return
	_seen_detections = sim.detections
	for monitor in monitors:
		monitor.refresh()
	_view.refresh_overlay()


func _monitor_for(camera_id: String) -> MonitorPanel:
	for monitor in monitors:
		if monitor.feed.id == camera_id:
			return monitor
	return monitors[0]


func _read_input() -> SimInput:
	var input := SimInput.new()
	input.move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	input.crouch = Input.is_action_pressed("crouch")
	input.interact_held = Input.is_action_pressed("interact")
	input.interact_pressed = Input.is_action_just_pressed("interact")
	input.restart = Input.is_action_just_pressed("restart")
	return input
