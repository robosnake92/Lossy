class_name CodecFeed
extends RefCounted

## What a luma block shows the player: sent (score at or over the threshold), noise
## (a nonzero score under it), or dropped (covered by the player but scoring zero).
enum Verdict { NONE, SENT, NOISE, DROPPED }
## One camera's codec state: the cached background, the decoded residual of the
## current frame, per-block scores and the picture a monitor shows. The residual
## is coded only inside a dirty region around the player.

var id: String = ""
## Origin of the camera in world raster coordinates, and its raster size.
var origin: Vector2i = Vector2i.ZERO
var width: int = 0
var height: int = 0
## Configured quality, and the quality currently in force (differs while diagnosing).
var base_quality: int = 50
var quality: int = 50
## Camera signal: the highest block score of the last update.
var signal_value: float = 0.0
## Block (camera-local block coordinates) holding the highest score, or (-1, -1).
var max_block: Vector2i = Vector2i(-1, -1)
var block_scores: PackedFloat32Array = PackedFloat32Array()
## RGB8 bytes of the monitor picture: the intra-coded background plus the decoded residual.
var display_rgb: PackedByteArray = PackedByteArray()
## Raster rectangle (camera-local) where the residual was coded last update.
var dirty: Rect2i = Rect2i()
## Luma blocks (camera-local block coordinates) the visible player's square touches.
var player_blocks: Rect2i = Rect2i()

var _grid: FloorGrid
var _balance: Balance
var _factor: int = 2
var _blocks_x: int = 0
var _blocks_y: int = 0
var _chroma_w: int = 0
var _player_ycc: Array[float] = [0.0, 0.0, 0.0]
var _bg_y: PackedFloat32Array
var _bg_cb: PackedFloat32Array
var _bg_cr: PackedFloat32Array
var _jpeg_y: PackedFloat32Array
var _jpeg_cb: PackedFloat32Array
var _jpeg_cr: PackedFloat32Array
var _jpeg_rgb: PackedByteArray
var _src_y: PackedFloat32Array
var _src_cb: PackedFloat32Array
var _src_cr: PackedFloat32Array
var _dec_y: PackedFloat32Array
var _dec_cb: PackedFloat32Array
var _dec_cr: PackedFloat32Array


func _init(camera: FloorDef.CameraDef, grid: FloorGrid, balance: Balance) -> void:
	id = camera.id
	_grid = grid
	_balance = balance
	_factor = balance.chroma_subsample
	var per_tile := float(FloorGrid.RASTER_PER_TILE)
	origin = Vector2i(roundi(camera.rect.position.x * per_tile), roundi(camera.rect.position.y * per_tile))
	var macro := 8 * _factor
	width = ceili(camera.rect.size.x * per_tile / macro) * macro
	height = ceili(camera.rect.size.y * per_tile / macro) * macro
	_blocks_x = width / 8
	_blocks_y = height / 8
	_chroma_w = width / _factor
	var player := balance.player_rgb
	var player_bytes := PackedByteArray([roundi(player.r * 255.0), roundi(player.g * 255.0), roundi(player.b * 255.0)])
	var planes := Codec.rgb_to_ycc(player_bytes, 1)
	_player_ycc = [planes[0][0], planes[1][0], planes[2][0]]
	base_quality = camera.quality
	block_scores.resize(_blocks_x * _blocks_y)
	_src_y.resize(width * height)
	_dec_y.resize(width * height)
	var chroma_count := _chroma_w * (height / _factor)
	_src_cb.resize(chroma_count)
	_src_cr.resize(chroma_count)
	_dec_cb.resize(chroma_count)
	_dec_cr.resize(chroma_count)
	rebuild_background(base_quality)


## Block score at which this camera sees the player. At the diagnostic quality the
## codec is lossless, so any change at all is signal and the threshold drops.
func threshold() -> float:
	if is_diagnosing():
		return _balance.detect_threshold_diagnostic
	return _balance.detect_threshold


func is_diagnosing() -> bool:
	return quality == _balance.quality_diagnostic


## One Verdict per luma block, row-major, for the last update.
func block_verdicts() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_blocks_x * _blocks_y)
	var limit := threshold()
	for by in _blocks_y:
		for bx in _blocks_x:
			var score := block_scores[by * _blocks_x + bx]
			var verdict := Verdict.NONE
			if score >= limit:
				verdict = Verdict.SENT
			elif score > 0.0:
				verdict = Verdict.NOISE
			elif player_blocks.has_point(Vector2i(bx, by)):
				verdict = Verdict.DROPPED
			out[by * _blocks_x + bx] = verdict
	return out


func blocks_x() -> int:
	return _blocks_x


func blocks_y() -> int:
	return _blocks_y


## Rasterizes the empty scene and intra-codes it at `new_quality`.
func rebuild_background(new_quality: int) -> void:
	quality = new_quality
	var bg_rgb := Rasterizer.render_background(_grid, origin, width, height)
	var planes := Codec.rgb_to_ycc(bg_rgb, width * height)
	_bg_y = planes[0]
	_bg_cb = planes[1]
	_bg_cr = planes[2]
	var decoded := Codec.encode_intra(_bg_y, _bg_cb, _bg_cr, width, height, _factor, quality)
	_jpeg_y = decoded[0]
	_jpeg_cb = decoded[1]
	_jpeg_cr = decoded[2]
	_jpeg_rgb.resize(width * height * 3)
	for i in width * height:
		Codec.ycc_to_rgb_bytes(_jpeg_y[i], _jpeg_cb[i], _jpeg_cr[i], _jpeg_rgb, i * 3)
	display_rgb = _jpeg_rgb.duplicate()
	signal_value = 0.0
	max_block = Vector2i(-1, -1)
	block_scores.fill(0.0)
	dirty = Rect2i()
	player_blocks = Rect2i()


## Re-encodes this frame. `player_raster` is the player's square in world raster
## coordinates; with `visible` false the player is not part of the frame.
func update(player_raster: Rect2i, visible: bool) -> void:
	_clear_dirty()
	signal_value = 0.0
	max_block = Vector2i(-1, -1)
	player_blocks = Rect2i()
	if not visible:
		return
	var local := Rect2i(player_raster.position - origin, player_raster.size).intersection(
			Rect2i(0, 0, width, height))
	if local.size.x <= 0 or local.size.y <= 0:
		return
	var bx0 := local.position.x / 8
	var by0 := local.position.y / 8
	player_blocks = Rect2i(bx0, by0, ceili(local.end.x / 8.0) - bx0, ceili(local.end.y / 8.0) - by0)
	var macro := 8 * _factor
	var x0 := (local.position.x / macro) * macro
	var y0 := (local.position.y / macro) * macro
	var x1 := mini(ceili(float(local.end.x) / macro) * macro, width)
	var y1 := mini(ceili(float(local.end.y) / macro) * macro, height)
	dirty = Rect2i(x0, y0, x1 - x0, y1 - y0)
	_load_residual(local)
	_code_region()
	_score_region()
	_paint_region()


func _load_residual(local: Rect2i) -> void:
	var norm := 1.0 / (_factor * _factor)
	for y in range(local.position.y, local.end.y):
		var cy := (y / _factor) * _chroma_w
		for x in range(local.position.x, local.end.x):
			var i := y * width + x
			_src_y[i] = _player_ycc[0] - _bg_y[i]
			var ci := cy + x / _factor
			_src_cb[ci] += (_player_ycc[1] - _bg_cb[i]) * norm
			_src_cr[ci] += (_player_ycc[2] - _bg_cr[i]) * norm


func _code_region() -> void:
	var luma_qt := Codec.luma_table(quality)
	var chroma_qt := Codec.chroma_table(quality)
	Codec.code_blocks(_src_y, _dec_y, width, dirty.position.x / 8, dirty.position.y / 8,
			dirty.end.x / 8, dirty.end.y / 8, luma_qt, 0.0)
	var cx0 := dirty.position.x / _factor / 8
	var cy0 := dirty.position.y / _factor / 8
	var cx1 := dirty.end.x / _factor / 8
	var cy1 := dirty.end.y / _factor / 8
	Codec.code_blocks(_src_cb, _dec_cb, _chroma_w, cx0, cy0, cx1, cy1, chroma_qt, 0.0)
	Codec.code_blocks(_src_cr, _dec_cr, _chroma_w, cx0, cy0, cx1, cy1, chroma_qt, 0.0)


func _score_region() -> void:
	var weight := _balance.chroma_weight
	var best := 0.0
	for by in range(dirty.position.y / 8, dirty.end.y / 8):
		for bx in range(dirty.position.x / 8, dirty.end.x / 8):
			var sum := 0.0
			for y in range(by * 8, by * 8 + 8):
				var cy := (y / _factor) * _chroma_w
				for x in range(bx * 8, bx * 8 + 8):
					var ci := cy + x / _factor
					sum += absf(_dec_y[y * width + x]) + weight * (absf(_dec_cb[ci]) + absf(_dec_cr[ci]))
			var score := sum / 64.0
			block_scores[by * _blocks_x + bx] = score
			if score > best:
				best = score
				max_block = Vector2i(bx, by)
	signal_value = best


func _paint_region() -> void:
	for y in range(dirty.position.y, dirty.end.y):
		var cy := (y / _factor) * _chroma_w
		for x in range(dirty.position.x, dirty.end.x):
			var i := y * width + x
			var ci := cy + x / _factor
			var dy := _dec_y[i]
			var dcb := _dec_cb[ci]
			var dcr := _dec_cr[ci]
			if dy != 0.0 or dcb != 0.0 or dcr != 0.0:
				Codec.ycc_to_rgb_bytes(_jpeg_y[i] + dy, _jpeg_cb[i] + dcb, _jpeg_cr[i] + dcr,
						display_rgb, i * 3)


## Returns the region coded last update to the background picture and zero residual.
func _clear_dirty() -> void:
	if dirty.size.x <= 0:
		return
	for y in range(dirty.position.y, dirty.end.y):
		var cy := (y / _factor) * _chroma_w
		for x in range(dirty.position.x, dirty.end.x):
			var i := y * width + x
			_src_y[i] = 0.0
			_dec_y[i] = 0.0
			var ci := cy + x / _factor
			_src_cb[ci] = 0.0
			_src_cr[ci] = 0.0
			_dec_cb[ci] = 0.0
			_dec_cr[ci] = 0.0
			var at := i * 3
			display_rgb[at] = _jpeg_rgb[at]
			display_rgb[at + 1] = _jpeg_rgb[at + 1]
			display_rgb[at + 2] = _jpeg_rgb[at + 2]
	for by in range(dirty.position.y / 8, dirty.end.y / 8):
		for bx in range(dirty.position.x / 8, dirty.end.x / 8):
			block_scores[by * _blocks_x + bx] = 0.0
	dirty = Rect2i()
