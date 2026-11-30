extends Control
## Entry screen. Confirm starts the default floor.

func _ready() -> void:
	var label := Label.new()
	label.text = "LOSSY\n\nPress Enter"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		GameFlow.start_floor(GameFlow.DEFAULT_FLOOR)
