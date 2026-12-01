class_name SettingsMenu
extends VBoxContainer
## Overlay default, master volume and fullscreen. Changes apply at once.

signal back_requested


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 12)
	var overlay := CheckButton.new()
	overlay.text = Strings.UI_OVERLAY_DEFAULT
	overlay.button_pressed = GameFlow.view.overlay_default
	overlay.toggled.connect(func(on: bool) -> void: GameFlow.view.overlay_default = on)
	add_child(overlay)
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 12)
	volume_row.add_child(UiStyle.label(Strings.UI_VOLUME, 20))
	var slider := HSlider.new()
	slider.min_value = -40.0
	slider.max_value = 0.0
	slider.step = 1.0
	slider.value = GameFlow.master_volume_db
	slider.custom_minimum_size = Vector2(220, 24)
	slider.value_changed.connect(GameFlow.set_master_volume_db)
	volume_row.add_child(slider)
	add_child(volume_row)
	var fullscreen := CheckButton.new()
	fullscreen.text = Strings.UI_FULLSCREEN
	fullscreen.button_pressed = GameFlow.fullscreen
	fullscreen.toggled.connect(GameFlow.set_fullscreen)
	add_child(fullscreen)
	var back := UiStyle.button(Strings.UI_BACK)
	back.pressed.connect(back_requested.emit)
	add_child(back)
	overlay.grab_focus.call_deferred()
