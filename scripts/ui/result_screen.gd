class_name ResultScreen
extends Control
## Shown over the world view when a floor ends: the clear time and peak alarm, or the
## frozen monitor frame that gave the player away. Reads the sim; never changes it.

signal next_requested
signal retry_requested
signal floor_select_requested

const AREA := Rect2(16, 80, 768, 512)
const FRAME_SCALE := 4
const OUTLINE_WIDTH := 3


## `has_next` offers the next floor; `ends_game` offers Continue to the end card instead.
func _init(sim: FloorSim, has_next: bool, ends_game: bool = false) -> void:
	theme = UiStyle.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.position = AREA.position
	panel.size = AREA.size
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	if sim.outcome == FloorSim.Outcome.CLEARED:
		_fill_cleared(column, sim)
	else:
		_fill_failed(column, sim)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	var first: Button = null
	if sim.outcome == FloorSim.Outcome.CLEARED and (has_next or ends_game):
		first = _add_button(buttons, Strings.UI_CONTINUE if ends_game else Strings.UI_NEXT, next_requested)
	var retry := _add_button(buttons, Strings.UI_RETRY, retry_requested)
	_add_button(buttons, Strings.UI_FLOOR_SELECT, floor_select_requested)
	UiStyle.focus_deferred(first if first != null else retry)


func _add_button(parent: Control, text: String, target: Signal) -> Button:
	var button := UiStyle.button(text)
	button.pressed.connect(target.emit)
	parent.add_child(button)
	return button


func _fill_cleared(column: VBoxContainer, sim: FloorSim) -> void:
	column.add_child(UiStyle.label(Strings.RESULT_CLEARED, 72, UiStyle.GOOD, UiStyle.retro()))
	var seconds := int(sim.time_seconds())
	column.add_child(UiStyle.label(Strings.RESULT_TIME % ("%02d:%02d" % [seconds / 60, seconds % 60]), 24))
	column.add_child(UiStyle.label(Strings.RESULT_PEAK % roundi(sim.peak_alarm), 24))


func _fill_failed(column: VBoxContainer, sim: FloorSim) -> void:
	var caught := sim.outcome == FloorSim.Outcome.FAILED_CAUGHT
	column.add_child(UiStyle.label(Strings.FAIL_CAUGHT if caught else Strings.FAIL_ALARM, 72, UiStyle.BAD, UiStyle.retro()))
	var failure := sim.failure
	if failure != null and failure.frame_size.x > 0:
		var frame := TextureRect.new()
		frame.texture = ImageTexture.create_from_image(_frame_image(failure))
		frame.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		column.add_child(frame)
		column.add_child(UiStyle.label(Strings.camera_label(failure.camera_id, _quality_of(sim, failure.camera_id), false), 20, UiStyle.DIM_TEXT))
	else:
		column.add_child(UiStyle.label(Strings.FAIL_NO_FEED, 20, UiStyle.DIM_TEXT))
	column.add_child(UiStyle.label(Strings.FAIL_CAUGHT_DETAIL if caught else Strings.FAIL_ALARM_DETAIL, 18, UiStyle.DIM_TEXT))


func _quality_of(sim: FloorSim, camera_id: String) -> int:
	for feed in sim.feeds:
		if feed.id == camera_id:
			return feed.quality
	return 0


## The camera's last frame at FRAME_SCALE, with the strongest block outlined in white.
func _frame_image(failure: SimEvent) -> Image:
	var image := Image.create_from_data(failure.frame_size.x, failure.frame_size.y, false,
			Image.FORMAT_RGB8, failure.frame_rgb)
	image.resize(image.get_width() * FRAME_SCALE, image.get_height() * FRAME_SCALE, Image.INTERPOLATE_NEAREST)
	if failure.block.x >= 0:
		var side := 8 * FRAME_SCALE
		var box := Rect2i(failure.block.x * side, failure.block.y * side, side, side)
		var edge := OUTLINE_WIDTH
		image.fill_rect(Rect2i(box.position, Vector2i(box.size.x, edge)), Color.WHITE)
		image.fill_rect(Rect2i(box.position.x, box.end.y - edge, box.size.x, edge), Color.WHITE)
		image.fill_rect(Rect2i(box.position, Vector2i(edge, box.size.y)), Color.WHITE)
		image.fill_rect(Rect2i(box.end.x - edge, box.position.y, edge, box.size.y), Color.WHITE)
	return image
