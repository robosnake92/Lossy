extends Control
## Shown after the last floor is cleared.


func _ready() -> void:
	theme = UiStyle.theme()
	var backdrop := ColorRect.new()
	backdrop.color = UiStyle.BACKGROUND
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	column.add_child(UiStyle.label(Strings.END_CARD_HEADING, 96, UiStyle.GOOD, UiStyle.retro()))
	for line in Strings.END_CARD_LINES:
		column.add_child(UiStyle.label(line, 22))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	column.add_child(spacer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var select := UiStyle.button(Strings.UI_FLOOR_SELECT)
	select.pressed.connect(GameFlow.open_floor_select)
	row.add_child(select)
	var title := UiStyle.button(Strings.UI_TITLE_SCREEN)
	title.pressed.connect(GameFlow.open_title)
	row.add_child(title)
	UiStyle.focus_deferred(select)
