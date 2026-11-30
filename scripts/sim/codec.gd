class_name Codec
extends RefCounted
## A JPEG-style transform codec: BT.601 colour, 8x8 orthonormal DCT, IJG
## quantization tables scaled by quality, and chroma subsampling.

const LUMA_BASE: PackedInt32Array = [
	16, 11, 10, 16, 24, 40, 51, 61,
	12, 12, 14, 19, 26, 58, 60, 55,
	14, 13, 16, 24, 40, 57, 69, 56,
	14, 17, 22, 29, 51, 87, 80, 62,
	18, 22, 37, 56, 68, 109, 103, 77,
	24, 35, 55, 64, 81, 104, 113, 92,
	49, 64, 78, 87, 103, 121, 120, 101,
	72, 92, 95, 98, 112, 100, 103, 99,
]

const CHROMA_BASE: PackedInt32Array = [
	17, 18, 24, 47, 99, 99, 99, 99,
	18, 21, 26, 66, 99, 99, 99, 99,
	24, 26, 56, 99, 99, 99, 99, 99,
	47, 66, 99, 99, 99, 99, 99, 99,
	99, 99, 99, 99, 99, 99, 99, 99,
	99, 99, 99, 99, 99, 99, 99, 99,
	99, 99, 99, 99, 99, 99, 99, 99,
	99, 99, 99, 99, 99, 99, 99, 99,
]

## _cos[u * 8 + x] is the orthonormal DCT-II basis value for frequency u at sample x.
static var _cos: PackedFloat32Array = _build_cos()
static var _tmp: PackedFloat32Array = _zeros(64)
static var _coef: PackedFloat32Array = _zeros(64)
static var _luma_tables: Dictionary = {}
static var _chroma_tables: Dictionary = {}


static func _zeros(count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	return out


static func _build_cos() -> PackedFloat32Array:
	var m := _zeros(64)
	for u in 8:
		var scale := sqrt(0.125) if u == 0 else 0.5
		for x in 8:
			m[u * 8 + x] = scale * cos((2 * x + 1) * u * PI / 16.0)
	return m


## IJG quality scaling of `base` (quality 1-100), as floats.
static func quant_table(base: PackedInt32Array, quality: int) -> PackedFloat32Array:
	var q := clampi(quality, 1, 100)
	var s := 5000.0 / q if q < 50 else 200.0 - 2.0 * q
	var out := _zeros(64)
	for i in 64:
		out[i] = float(clampi(floori((base[i] * s + 50.0) / 100.0), 1, 255))
	return out


static func luma_table(quality: int) -> PackedFloat32Array:
	if not _luma_tables.has(quality):
		_luma_tables[quality] = quant_table(LUMA_BASE, quality)
	return _luma_tables[quality]


static func chroma_table(quality: int) -> PackedFloat32Array:
	if not _chroma_tables.has(quality):
		_chroma_tables[quality] = quant_table(CHROMA_BASE, quality)
	return _chroma_tables[quality]


## Forward DCT of the 8x8 block at (x0, y0) of `plane` after subtracting `shift`.
## `out` receives 64 coefficients, row = vertical frequency.
static func fdct(plane: PackedFloat32Array, stride: int, x0: int, y0: int, shift: float,
		out: PackedFloat32Array) -> void:
	for y in 8:
		var row := (y0 + y) * stride + x0
		for u in 8:
			var cu := u * 8
			var s := 0.0
			for x in 8:
				s += _cos[cu + x] * (plane[row + x] - shift)
			_tmp[y * 8 + u] = s
	for v in 8:
		var cv := v * 8
		for u in 8:
			var s := 0.0
			for y in 8:
				s += _cos[cv + y] * _tmp[y * 8 + u]
			out[v * 8 + u] = s


## Inverse DCT of `coef`, plus `shift`, written to the 8x8 block at (x0, y0) of `dst`.
static func idct(coef: PackedFloat32Array, dst: PackedFloat32Array, stride: int, x0: int, y0: int,
		shift: float) -> void:
	for v in 8:
		for x in 8:
			var s := 0.0
			for u in 8:
				s += _cos[u * 8 + x] * coef[v * 8 + u]
			_tmp[v * 8 + x] = s
	for y in 8:
		var row := (y0 + y) * stride + x0
		for x in 8:
			var s := 0.0
			for v in 8:
				s += _cos[v * 8 + y] * _tmp[v * 8 + x]
			dst[row + x] = s + shift


static func _block_is_zero(src: PackedFloat32Array, stride: int, x0: int, y0: int) -> bool:
	for y in 8:
		var row := (y0 + y) * stride + x0
		for x in 8:
			if src[row + x] != 0.0:
				return false
	return true


## Transforms, quantizes (rounding half away from zero) and reconstructs one block.
## With `shift` 0 the block is a residual: an all-zero source is skipped and `dst` is
## expected to hold zeros already. Returns true when any quantized coefficient survived;
## otherwise the decoded block is flat at `shift`.
static func code_block(src: PackedFloat32Array, src_stride: int, x0: int, y0: int,
		dst: PackedFloat32Array, dst_stride: int, qt: PackedFloat32Array, shift: float) -> bool:
	if shift == 0.0 and _block_is_zero(src, src_stride, x0, y0):
		return false
	fdct(src, src_stride, x0, y0, shift, _coef)
	var any := false
	for i in 64:
		var q := roundf(_coef[i] / qt[i])
		if q != 0.0:
			any = true
		_coef[i] = q * qt[i]
	if any:
		idct(_coef, dst, dst_stride, x0, y0, shift)
	elif shift != 0.0:
		for y in 8:
			var row := (y0 + y) * dst_stride + x0
			for x in 8:
				dst[row + x] = shift
	return any


## Codes every 8x8 block of the block-coordinate rectangle [bx0, bx1) x [by0, by1).
static func code_blocks(src: PackedFloat32Array, dst: PackedFloat32Array, stride: int,
		bx0: int, by0: int, bx1: int, by1: int, qt: PackedFloat32Array, shift: float) -> void:
	for by in range(by0, by1):
		for bx in range(bx0, bx1):
			code_block(src, stride, bx * 8, by * 8, dst, stride, qt, shift)


## Box-average downsample by `factor`.
static func subsample(plane: PackedFloat32Array, w: int, h: int, factor: int) -> PackedFloat32Array:
	var sw := w / factor
	var sh := h / factor
	var out := _zeros(sw * sh)
	var norm := 1.0 / (factor * factor)
	for y in sh:
		for x in sw:
			var s := 0.0
			for dy in factor:
				var row := (y * factor + dy) * w + x * factor
				for dx in factor:
					s += plane[row + dx]
			out[y * sw + x] = s * norm
	return out


## Nearest-neighbour upsample by `factor`.
static func upsample(plane: PackedFloat32Array, sw: int, sh: int, factor: int) -> PackedFloat32Array:
	var w := sw * factor
	var out := _zeros(w * sh * factor)
	for y in sh * factor:
		var src_row := (y / factor) * sw
		for x in w:
			out[y * w + x] = plane[src_row + x / factor]
	return out


## Splits RGB8 bytes into BT.601 full-range Y, Cb and Cr planes (0-255 scale).
static func rgb_to_ycc(rgb: PackedByteArray, count: int) -> Array[PackedFloat32Array]:
	var y := _zeros(count)
	var cb := _zeros(count)
	var cr := _zeros(count)
	for i in count:
		var r := float(rgb[i * 3])
		var g := float(rgb[i * 3 + 1])
		var b := float(rgb[i * 3 + 2])
		y[i] = 0.299 * r + 0.587 * g + 0.114 * b
		cb[i] = 128.0 - 0.168736 * r - 0.331264 * g + 0.5 * b
		cr[i] = 128.0 + 0.5 * r - 0.418688 * g - 0.081312 * b
	return [y, cb, cr]


## Writes the RGB8 bytes of one pixel to `out` at byte offset `at`, clamped.
static func ycc_to_rgb_bytes(y: float, cb: float, cr: float, out: PackedByteArray, at: int) -> void:
	var r := y + 1.402 * (cr - 128.0)
	var g := y - 0.344136 * (cb - 128.0) - 0.714136 * (cr - 128.0)
	var b := y + 1.772 * (cb - 128.0)
	out[at] = clampi(roundi(r), 0, 255)
	out[at + 1] = clampi(roundi(g), 0, 255)
	out[at + 2] = clampi(roundi(b), 0, 255)


## Intra-codes a frame (level shift 128) and returns the decoded Y, Cb and Cr planes at full
## resolution. `w` and `h` must be multiples of 8 * `factor`.
static func encode_intra(y: PackedFloat32Array, cb: PackedFloat32Array, cr: PackedFloat32Array,
		w: int, h: int, factor: int, quality: int) -> Array[PackedFloat32Array]:
	var luma := _zeros(w * h)
	code_blocks(y, luma, w, 0, 0, w / 8, h / 8, luma_table(quality), 128.0)
	var cw := w / factor
	var ch := h / factor
	var chroma_qt := chroma_table(quality)
	var out_cb := _zeros(cw * ch)
	var out_cr := _zeros(cw * ch)
	code_blocks(subsample(cb, w, h, factor), out_cb, cw, 0, 0, cw / 8, ch / 8, chroma_qt, 128.0)
	code_blocks(subsample(cr, w, h, factor), out_cr, cw, 0, 0, cw / 8, ch / 8, chroma_qt, 128.0)
	return [luma, upsample(out_cb, cw, ch, factor), upsample(out_cr, cw, ch, factor)]
