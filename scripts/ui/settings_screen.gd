extends Control
## Settings reached from the title screen.


func _ready() -> void:
	theme = UiStyle.theme()
	var backdrop := ColorRect.new()
	backdrop.color = UiStyle.BACKGROUND
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18)
	add_child(column)
	column.add_child(UiStyle.label(Strings.UI_SETTINGS_HEADING, 72, UiStyle.TEXT, UiStyle.retro()))
	var menu := SettingsMenu.new()
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.back_requested.connect(GameFlow.open_title)
	column.add_child(menu)
