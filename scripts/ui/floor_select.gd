extends Control
## Floor select: the eight floors in order; a floor unlocks once the one before it is cleared.


func _ready() -> void:
	theme = UiStyle.theme()
	var backdrop := ColorRect.new()
	backdrop.color = UiStyle.BACKGROUND
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	column.add_child(UiStyle.label(Strings.UI_SELECT_HEADING, 72, UiStyle.TEXT, UiStyle.retro()))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	var focus: Button = null
	var wanted := GameFlow.first_uncleared_floor()
	for i in GameFlow.FLOOR_ORDER.size():
		var floor_id: String = GameFlow.FLOOR_ORDER[i]
		var button := UiStyle.button(_caption(i, floor_id))
		button.custom_minimum_size = Vector2(420, 48)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if GameFlow.is_unlocked(floor_id):
			button.pressed.connect(GameFlow.start_floor.bind(floor_id))
			if focus == null or floor_id == wanted:
				focus = button
		else:
			button.disabled = true
		grid.add_child(button)
	var back := UiStyle.button(Strings.UI_BACK)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(GameFlow.open_title)
	column.add_child(back)
	UiStyle.focus_deferred(focus if focus != null else back)


func _caption(index: int, floor_id: String) -> String:
	var mark := ""
	if GameFlow.is_cleared(floor_id):
		mark = "  " + Strings.UI_CLEARED_MARK
	elif not GameFlow.is_unlocked(floor_id):
		mark = "  " + Strings.UI_LOCKED
	return "%d  %s%s" % [index + 1, Strings.floor_name(floor_id), mark]
