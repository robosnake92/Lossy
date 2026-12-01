extends Control
## Title: the codec-rendered logo on a monitor bezel, then Start / Floor select /
## Settings / Quit.

const LOGO_SCALE := 4
const BEZEL := 4


func _ready() -> void:
	theme = UiStyle.theme()
	var backdrop := ColorRect.new()
	backdrop.color = UiStyle.BACKGROUND
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	column.add_child(_logo_monitor())
	var tag := UiStyle.label("CAM-A Q%d" % LogoImage.QUALITY, 20, UiStyle.DIM_TEXT, UiStyle.retro())
	column.add_child(tag)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	column.add_child(spacer)
	var any_progress := not GameFlow.cleared.is_empty()
	var first := _entry(column, Strings.UI_CONTINUE if any_progress else Strings.UI_START,
			func() -> void: GameFlow.start_floor(GameFlow.first_uncleared_floor()))
	_entry(column, Strings.UI_FLOOR_SELECT, GameFlow.open_floor_select)
	_entry(column, Strings.UI_SETTINGS, GameFlow.open_settings)
	_entry(column, Strings.UI_QUIT, func() -> void: get_tree().quit())
	UiStyle.focus_deferred(first)


func _logo_monitor() -> Control:
	var image := LogoImage.build(GameFlow.balance.chroma_subsample)
	image.convert(Image.FORMAT_RGBA8)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = UiStyle.PANEL
	box.border_color = Surfaces.CAMERA_COLORS["cam_a"]
	box.set_border_width_all(BEZEL)
	box.set_content_margin_all(BEZEL)
	frame.add_theme_stylebox_override("panel", box)
	var logo := TextureRect.new()
	logo.texture = ImageTexture.create_from_image(image)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.custom_minimum_size = Vector2(image.get_size() * LOGO_SCALE)
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	frame.add_child(logo)
	return frame


func _entry(column: VBoxContainer, text: String, action: Callable) -> Button:
	var button := UiStyle.button(text)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	column.add_child(button)
	return button
