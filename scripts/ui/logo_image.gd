class_name LogoImage
extends RefCounted
## The title logo: block letters drawn into a small raster and sent through the same
## intra codec the cameras use, at a very low quality, so the logo is codec output.
## Every letter stroke is one 8 px codec block wide and sits on the block grid.

const SIZE := Vector2i(160, 48)
const QUALITY := 8
const CELL := 8
const GLYPH_COLUMNS := 3
const GAP := 1
const TOP_ROW := 1
const BACKGROUND := Color8(24, 26, 36)
const INK := Color8(236, 150, 100)
const GLYPHS := {
	"L": ["#..", "#..", "#..", "#..", "###"],
	"O": ["###", "#.#", "#.#", "#.#", "###"],
	"S": ["###", "#..", "###", "..#", "###"],
	"Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
}


## RGB8 image of `Strings.TITLE` followed by a cursor block, after the codec.
static func build(chroma_subsample: int = 2) -> Image:
	var count := SIZE.x * SIZE.y
	var rgb := PackedByteArray()
	rgb.resize(count * 3)
	for i in count:
		rgb[i * 3] = BACKGROUND.r8
		rgb[i * 3 + 1] = BACKGROUND.g8
		rgb[i * 3 + 2] = BACKGROUND.b8
	var title := Strings.TITLE
	var pitch := GLYPH_COLUMNS + GAP
	for letter in title.length():
		var rows: Array = GLYPHS.get(title[letter], [])
		for row in rows.size():
			for col in GLYPH_COLUMNS:
				if String(rows[row])[col] == "#":
					_fill_cell(rgb, letter * pitch + col, TOP_ROW + row)
	_fill_cell(rgb, title.length() * pitch - GAP, TOP_ROW + 4)
	var planes := Codec.rgb_to_ycc(rgb, count)
	var decoded := Codec.encode_intra(planes[0], planes[1], planes[2], SIZE.x, SIZE.y, chroma_subsample, QUALITY)
	var out := PackedByteArray()
	out.resize(count * 3)
	for i in count:
		Codec.ycc_to_rgb_bytes(decoded[0][i], decoded[1][i], decoded[2][i], out, i * 3)
	return Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8, out)


static func _fill_cell(rgb: PackedByteArray, cell_x: int, cell_y: int) -> void:
	for dy in CELL:
		for dx in CELL:
			var at := ((cell_y * CELL + dy) * SIZE.x + cell_x * CELL + dx) * 3
			rgb[at] = INK.r8
			rgb[at + 1] = INK.g8
			rgb[at + 2] = INK.b8
