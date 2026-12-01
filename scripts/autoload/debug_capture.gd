extends Node
## CLI screenshot capture for visual verification. Needs a windowed run.
##
##   godot --audio-driver Dummy -- --capture --out .orch/shots/name.png
##         [--floor <floor_id>] [--frames N] [--pos x,y] [--crouch] [--hide]
##         [--quality Q]
##         [--overlay on|off]
##
## --frames sets how many frames the scene settles before the shot. --pos places the
## player (world px), --quality overrides every camera's quality, --crouch crouches there and --hide presses interact on arrival.

const DEFAULT_SETTLE_FRAMES := 30

var _capture_mode: bool = false


func _ready() -> void:
	var args := CliArgs.parse()
	_capture_mode = args.has("capture")
	if _capture_mode:
		_capture.call_deferred(args)


func is_capture_run() -> bool:
	return _capture_mode


func _capture(args: Dictionary) -> void:
	var setup: Dictionary = {}
	if args.has("pos"):
		var parts := String(args["pos"]).split(",")
		setup["pos"] = Vector2(float(parts[0]), float(parts[1]))
	if args.has("quality"):
		setup["quality"] = int(args["quality"])
	setup["crouch"] = args.has("crouch")
	setup["hide"] = args.has("hide")
	GameFlow.capture_setup = setup
	GameFlow.start_floor(String(args.get("floor", GameFlow.DEFAULT_FLOOR)))
	if args.has("overlay"):
		GameFlow.view.overlay_on = String(args["overlay"]) != "off"
	for i in int(args.get("frames", DEFAULT_SETTLE_FRAMES)):
		await get_tree().process_frame
	var ok := _save_viewport_png(String(args.get("out", ".orch/shots/capture.png")))
	get_tree().quit(0 if ok else 1)


func _save_viewport_png(out_path: String) -> bool:
	var abs_path := out_path
	if not abs_path.is_absolute_path():
		abs_path = ProjectSettings.globalize_path("res://").path_join(out_path)
	if DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir()) != OK:
		push_error("capture: cannot create directory for " + abs_path)
		return false
	var image := get_viewport().get_texture().get_image()
	if image.save_png(abs_path) != OK:
		push_error("capture: failed to save " + abs_path)
		return false
	print("captured: " + abs_path)
	return true
