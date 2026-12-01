class_name UiStyle
extends RefCounted
## Shared look for menus and result screens: palette, fonts and a Theme built in code.

const BACKGROUND := Color8(14, 16, 22)
const PANEL := Color8(36, 40, 52)
const PANEL_LIGHT := Color8(56, 62, 80)
const TEXT := Color8(220, 224, 232)
const DIM_TEXT := Color8(130, 136, 150)
const GOOD := Color8(80, 230, 140)
const BAD := Color8(255, 70, 70)

static var _theme: Theme


static func mono() -> Font:
	return load("res://assets/fonts/SpaceMono-Regular.ttf")


static func mono_bold() -> Font:
	return load("res://assets/fonts/SpaceMono-Bold.ttf")


static func retro() -> Font:
	return load("res://assets/fonts/VT323-Regular.ttf")


static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font = mono()
	_theme.default_font_size = 18
	for type_name in ["Button", "CheckButton"]:
		_theme.set_font_size("font_size", type_name, 20)
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			_theme.set_color(color_name, type_name, TEXT)
		_theme.set_color("font_disabled_color", type_name, DIM_TEXT)
		_theme.set_stylebox("disabled", type_name, _box(BACKGROUND, PANEL_LIGHT))
		_theme.set_stylebox("normal", type_name, _box(PANEL, DIM_TEXT))
		_theme.set_stylebox("hover", type_name, _box(PANEL_LIGHT, TEXT))
		_theme.set_stylebox("pressed", type_name, _box(PANEL_LIGHT, TEXT))
		_theme.set_stylebox("focus", type_name, _box(PANEL_LIGHT, TEXT, 3))
	_theme.set_color("font_color", "Label", TEXT)
	return _theme


static func panel_box() -> StyleBoxFlat:
	return _box(BACKGROUND, PANEL_LIGHT, 2)


static func _box(fill: Color, border: Color, border_width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box


static func label(text: String, size: int, color: Color = TEXT, font: Font = null) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_font_override("font", font if font != null else mono())
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node


static func button(text: String) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(200, 44)
	node.focus_entered.connect(Sfx.ui_move)
	node.pressed.connect(Sfx.ui_select)
	return node


## Gives `control` keyboard focus once the current frame is done, if it is still in the tree.
static func focus_deferred(control: Control) -> void:
	var target: WeakRef = weakref(control)
	(func() -> void:
		var node: Control = target.get_ref()
		if node != null and node.is_inside_tree():
			node.grab_focus()).call_deferred()
