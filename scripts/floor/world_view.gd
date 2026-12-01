class_name WorldView
extends Node2D
## Draws the floor exactly as cameras sample it, plus camera grids, the player and markers.
## Reads sim state; never writes it.

const BLOCK_LINE_COLOR := Color(1, 1, 1, 0.10)
const MACRO_LINE_COLOR := Color(1, 1, 1, 0.22)
const CHEVRON_COLOR := Color(1, 1, 1, 1)
const CHEVRON_SEEN_COLOR := OverlayPaint.SENT_COLOR
const OVERLAY_ALPHA := 0.22
const BLOCK_PX := 32
const CHEVRON_GAP := 6.0

var _sim: FloorSim
var _floor_texture: ImageTexture
var overlay_on: bool = true
## Per camera: one CodecFeed.Verdict per luma block, from the last detection pass.
var _verdicts: Array[PackedByteArray] = []


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(sim: FloorSim) -> void:
	_sim = sim
	_verdicts.clear()
	_rebuild_floor_texture()
	queue_redraw()


## Reads the feeds' block verdicts after a detection pass.
func refresh_overlay() -> void:
	_verdicts.clear()
	for feed in _sim.feeds:
		_verdicts.append(feed.block_verdicts())


func _process(_delta: float) -> void:
	queue_redraw()


func _rebuild_floor_texture() -> void:
	var grid := _sim.grid
	var w := grid.width * FloorGrid.RASTER_PER_TILE
	var h := grid.height * FloorGrid.RASTER_PER_TILE
	var image := Image.create(w, h, false, Image.FORMAT_RGB8)
	for ry in h:
		for rx in w:
			image.set_pixel(rx, ry, grid.raster_color(rx, ry))
	_floor_texture = ImageTexture.create_from_image(image)


func _draw() -> void:
	if _sim == null:
		return
	var grid := _sim.grid
	draw_texture_rect(_floor_texture, Rect2(0, 0, grid.width * FloorGrid.TILE, grid.height * FloorGrid.TILE), false)
	for i in _sim.def.cameras.size():
		var camera := _sim.def.cameras[i]
		if overlay_on and i < _verdicts.size():
			_draw_verdicts(camera, _sim.feeds[i], _verdicts[i])
		_draw_camera_grid(camera)
	_draw_player()


func _draw_camera_grid(camera: FloorDef.CameraDef) -> void:
	var rect := Rect2(camera.rect.position * FloorGrid.TILE, camera.rect.size * FloorGrid.TILE)
	var step := float(BLOCK_PX)
	var x := rect.position.x + step
	while x < rect.end.x:
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), BLOCK_LINE_COLOR, 1.0)
		x += step
	var y := rect.position.y + step
	while y < rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), BLOCK_LINE_COLOR, 1.0)
		y += step
	if overlay_on:
		_draw_macro_lines(rect)
	var color: Color = Surfaces.CAMERA_COLORS.get(camera.id, Color.WHITE)
	color.a = 0.7
	draw_rect(rect, color, false, 2.0)


func _draw_macro_lines(rect: Rect2) -> void:
	var step := float(BLOCK_PX * _sim.balance.chroma_subsample)
	var x := rect.position.x + step
	while x < rect.end.x:
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), MACRO_LINE_COLOR, 1.0)
		x += step
	var y := rect.position.y + step
	while y < rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), MACRO_LINE_COLOR, 1.0)
		y += step


func _draw_verdicts(camera: FloorDef.CameraDef, feed: CodecFeed, verdicts: PackedByteArray) -> void:
	var origin := camera.rect.position * FloorGrid.TILE
	for i in verdicts.size():
		if verdicts[i] == CodecFeed.Verdict.NONE:
			continue
		var block := Vector2(i % feed.blocks_x(), i / feed.blocks_x())
		var rect := Rect2(origin + block * BLOCK_PX, Vector2(BLOCK_PX, BLOCK_PX))
		OverlayPaint.draw_block(self, rect, verdicts[i], OVERLAY_ALPHA, 8.0, 1.0)


func _seen() -> bool:
	for feed in _sim.feeds:
		if _sim.is_seen_by(feed):
			return true
	return false


func _draw_player() -> void:
	var balance := _sim.balance
	if _sim.hidden:
		var locker := FloorGrid.tile_center(_sim.locker_tile)
		_draw_chevron(Vector2(locker.x, locker.y - FloorGrid.TILE * 0.5 - CHEVRON_GAP), 0.5)
		return
	var px := balance.raster_scale
	var cells := Rasterizer.square_raster_rect(_sim.pos, _sim.player_half(), px)
	draw_rect(Rect2(Vector2(cells.position * px), Vector2(cells.size * px)), balance.player_rgb)
	_draw_chevron(Vector2(_sim.pos.x, _sim.pos.y - _sim.player_half() - CHEVRON_GAP), 1.0)


func _draw_chevron(tip: Vector2, alpha: float) -> void:
	var color := CHEVRON_SEEN_COLOR if _seen() else CHEVRON_COLOR
	color.a = alpha
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -5), tip + Vector2(4, -5), tip]), color)
