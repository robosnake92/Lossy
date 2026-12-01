class_name MonitorPanel
extends Node2D
## One camera's monitor: the codec's picture, the verdict overlay, a signal bar and a label.
## The picture is the codec output pixel for pixel; only the cosmetic shader sits on it.

const FRAME := 4
const FEED_SIZE := Vector2i(288, 192)
const SCALE := 3
const BLOCK_PX := 8 * SCALE
const SLOT_SIZE := Vector2(296.0, 200.0)
const BAR_X := 304.0
const BAR_SIZE := Vector2(20.0, 192.0)
const TEXT_X := 332.0
const BAR_MAX := 1.5
const PANEL_COLOR := Color8(36, 40, 52)
const SCREEN_COLOR := Color8(14, 16, 22)
const TEXT_COLOR := Color8(220, 224, 232)
const DIM_TEXT_COLOR := Color8(130, 136, 150)
const FILL_COLOR := Color8(150, 170, 200)
const ALERT_PIP_MS := 400
const TEAR_MS := 150
const TEAR_MAX_PX := 6.0
const LABEL_BLINK_MS := 250
const FAIL_OUTLINE_WIDTH := 3.0

var feed: CodecFeed
## The picture last uploaded to the texture.
var last_image: Image
## One CodecFeed.Verdict per luma block for the last refresh.
var overlay_verdicts: PackedByteArray = PackedByteArray()
var overlay_on: bool = true
## Luma block (camera-local) outlined after the floor was lost on this camera, or (-1, -1).
var fail_block: Vector2i = Vector2i(-1, -1)

var _sprite: Sprite2D
var _overlay: OverlayLayer
var _texture: ImageTexture
var _origin: Vector2 = Vector2.ZERO
var _pip_until_ms: int = 0
var _tear_until_ms: int = 0
var _material: ShaderMaterial
var _label_font: Font = load("res://assets/fonts/VT323-Regular.ttf")
var _id_color: Color = Color.WHITE


func _init(camera_feed: CodecFeed) -> void:
	feed = camera_feed
	_id_color = Surfaces.CAMERA_COLORS.get(feed.id, Color.WHITE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var feed_px := Vector2(feed.width * SCALE, feed.height * SCALE)
	_origin = Vector2(FRAME, FRAME) + (Vector2(FEED_SIZE) - feed_px) * 0.5
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.position = _origin
	_sprite.scale = Vector2(SCALE, SCALE)
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/monitor.gdshader")
	_material.set_shader_parameter("feed_px", feed_px)
	_sprite.material = _material
	add_child(_sprite)
	_overlay = OverlayLayer.new()
	_overlay.panel = self
	add_child(_overlay)
	refresh()


func _process(_delta: float) -> void:
	_material.set_shader_parameter("tear", TEAR_MAX_PX if Time.get_ticks_msec() < _tear_until_ms else 0.0)
	queue_redraw()
	_overlay.queue_redraw()


## Uploads the feed's current picture and recomputes the verdicts.
func refresh() -> void:
	last_image = Image.create_from_data(feed.width, feed.height, false, Image.FORMAT_RGB8, feed.display_rgb)
	if _texture == null:
		_texture = ImageTexture.create_from_image(last_image)
		_sprite.texture = _texture
	else:
		_texture.update(last_image)
	overlay_verdicts = feed.block_verdicts()


func show_failure(block: Vector2i) -> void:
	fail_block = block


func flash_alert() -> void:
	_pip_until_ms = Time.get_ticks_msec() + ALERT_PIP_MS
	_tear_until_ms = Time.get_ticks_msec() + TEAR_MS


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SLOT_SIZE), _id_color)
	draw_rect(Rect2(Vector2(FRAME, FRAME), Vector2(FEED_SIZE)), SCREEN_COLOR)
	_draw_signal_bar()
	_draw_side_text()


func _draw_signal_bar() -> void:
	var bar := Rect2(Vector2(BAR_X, FRAME), BAR_SIZE)
	draw_rect(bar, PANEL_COLOR)
	var limit := feed.threshold()
	var seen := feed.signal_value >= limit
	var level := clampf(feed.signal_value / limit, 0.0, BAR_MAX) / BAR_MAX
	var fill_height := bar.size.y * level
	draw_rect(Rect2(bar.position.x, bar.end.y - fill_height, bar.size.x, fill_height),
			OverlayPaint.SENT_COLOR if seen else FILL_COLOR)
	var mark_y := bar.end.y - bar.size.y / BAR_MAX
	draw_line(Vector2(bar.position.x - 3.0, mark_y), Vector2(bar.end.x + 3.0, mark_y), TEXT_COLOR, 2.0)


func _draw_side_text() -> void:
	var diagnosing := feed.is_diagnosing()
	var blink_off := diagnosing and (Time.get_ticks_msec() / LABEL_BLINK_MS) % 2 == 1
	if not blink_off:
		draw_string(_label_font, Vector2(TEXT_X, FRAME + 18.0),
				Strings.camera_label(feed.id, feed.quality, diagnosing),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TEXT_COLOR)
	var limit := feed.threshold()
	draw_string(_label_font, Vector2(TEXT_X, FRAME + 42.0), "%.1f / %.1f" % [feed.signal_value, limit],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, DIM_TEXT_COLOR)
	var seen := feed.signal_value >= limit
	draw_string(_label_font, Vector2(TEXT_X, FRAME + 66.0), Strings.SIGNAL_SENT if seen else Strings.SIGNAL_QUIET,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, OverlayPaint.SENT_COLOR if seen else DIM_TEXT_COLOR)
	if Time.get_ticks_msec() < _pip_until_ms:
		draw_circle(Vector2(TEXT_X + 100.0, FRAME + 12.0), 4.0, OverlayPaint.SENT_COLOR)


## Paints the verdict tints; called from the overlay layer's draw callback.
func paint_overlay(canvas: CanvasItem) -> void:
	if overlay_on:
		_paint_verdicts(canvas)
	if fail_block.x >= 0:
		var box := Rect2(_origin + Vector2(fail_block * BLOCK_PX), Vector2(BLOCK_PX, BLOCK_PX))
		canvas.draw_rect(box, Color.WHITE, false, FAIL_OUTLINE_WIDTH)


func _paint_verdicts(canvas: CanvasItem) -> void:
	var blocks_x := feed.blocks_x()
	for i in overlay_verdicts.size():
		var verdict := overlay_verdicts[i]
		if verdict == CodecFeed.Verdict.NONE:
			continue
		var rect := Rect2(_origin + Vector2((i % blocks_x) * BLOCK_PX, (i / blocks_x) * BLOCK_PX),
				Vector2(BLOCK_PX, BLOCK_PX))
		OverlayPaint.draw_block(canvas, rect, verdict, 0.35, 6.0, 2.0)


class OverlayLayer extends Node2D:
	var panel: MonitorPanel

	func _draw() -> void:
		panel.paint_overlay(self)
