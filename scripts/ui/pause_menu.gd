class_name PauseMenu
extends CanvasLayer
## Pause overlay: Resume, Restart, Settings, Floor select, Quit to title. Runs while the
## tree is paused.

signal resume_requested
signal restart_requested

const AREA := Rect2(16, 80, 768, 512)

var _content: Control
var _column: VBoxContainer


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_content = Control.new()
	_content.theme = UiStyle.theme()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	var panel := PanelContainer.new()
	panel.position = AREA.position
	panel.size = AREA.size
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	_content.add_child(panel)
	_column = VBoxContainer.new()
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 12)
	panel.add_child(_column)


func open() -> void:
	get_tree().paused = true
	Sfx.pause_floor_loops()
	visible = true
	_show_main()


func close() -> void:
	visible = false
	get_tree().paused = false
	Sfx.floor_started()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
		resume_requested.emit()


func _clear() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()


func _show_main() -> void:
	_clear()
	_column.add_child(UiStyle.label(Strings.UI_PAUSED, 72, UiStyle.TEXT, UiStyle.retro()))
	var resume := _entry(Strings.UI_RESUME, func() -> void:
		close()
		resume_requested.emit())
	_entry(Strings.UI_RESTART, func() -> void:
		close()
		restart_requested.emit())
	_entry(Strings.UI_SETTINGS, _show_settings)
	_entry(Strings.UI_FLOOR_SELECT, GameFlow.open_floor_select)
	_entry(Strings.UI_QUIT_TO_TITLE, GameFlow.quit_to_title)
	UiStyle.focus_deferred(resume)


func _show_settings() -> void:
	_clear()
	_column.add_child(UiStyle.label(Strings.UI_SETTINGS, 72, UiStyle.TEXT, UiStyle.retro()))
	var menu := SettingsMenu.new()
	menu.back_requested.connect(_show_main)
	_column.add_child(menu)


func _entry(text: String, action: Callable) -> Button:
	var button := UiStyle.button(text)
	button.pressed.connect(action)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(button)
	return button
