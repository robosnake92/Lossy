extends SceneTree
## Renders the verdict matrix as a PNG contact sheet and prints the measured scores:
## godot --headless --audio-driver Dummy -s scripts/tools/verdict_sheet.gd -- --out .orch/shots/p1_verdict.png
##
## Each cell shows the monitor picture at 4x (left) and the change against the
## background picture, amplified 8x (right), with a verdict bar underneath: green
## for HIDDEN, red for SEEN, its length the score against the threshold.

const SCALE := 4
const RASTER := 32
const PICTURE := RASTER * SCALE
const CELL_W := PICTURE * 2 + 12
const CELL_H := PICTURE + 24
const LABEL_W := 56
const HIDDEN_COLOR := Color8(60, 200, 110)
const SEEN_COLOR := Color8(230, 60, 60)
const GLYPHS := {
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111",
	"3": "111001111001111", "4": "101101111001001", "5": "111100111001111",
	"6": "111100111101111", "7": "111001001001001", "8": "111101111101111",
	"9": "111101111001111", ".": "000000000000010", "M": "101111111101101",
}


func _initialize() -> void:
	var args := CliArgs.parse()
	var out_path: String = args.get("out", ".orch/shots/p1_verdict.png")
	var balance := Balance.new()
	var rows := VerdictCases.CASES.size()
	var sheet := Image.create(LABEL_W + CELL_W * 3, CELL_H * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color8(24, 26, 32))
	for r in rows:
		var row: Dictionary = VerdictCases.CASES[r]
		_draw_text(sheet, row.id, 4, r * CELL_H + 8, 3, Color.WHITE)
		var line := "%s" % row.id
		for c in 3:
			var feed := VerdictCases.make_feed(row.surface, row.qualities[c], balance)
			var before := feed.display_rgb.duplicate()
			var value := VerdictCases.score(feed, VerdictCases.patch(row.crouch, row.where))
			var threshold := feed.threshold()
			var seen := value >= threshold
			var x0 := LABEL_W + c * CELL_W
			var y0 := r * CELL_H
			_draw_picture(sheet, feed.display_rgb, before, x0, y0)
			var bar := SEEN_COLOR if seen else HIDDEN_COLOR
			var length := int(minf(value / threshold, 1.5) * (PICTURE * 2) / 1.5)
			sheet.fill_rect(Rect2i(x0, y0 + PICTURE + 4, length, 8), bar)
			var mark := x0 + int(PICTURE * 2 / 1.5)
			sheet.fill_rect(Rect2i(mark, y0 + PICTURE + 2, 2, 12), Color.WHITE)
			_draw_text(sheet, "%.2f" % value, x0, y0 + PICTURE + 14, 1, Color.WHITE)
			line += "  q%d %.2f %s" % [row.qualities[c], value, "SEEN" if seen else "HIDDEN"]
		print(line)
	var dir := out_path.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var error := sheet.save_png(out_path)
	print("wrote %s (%d)" % [out_path, error])
	quit(0 if error == OK else 1)


func _draw_picture(sheet: Image, shown: PackedByteArray, background: PackedByteArray,
		x0: int, y0: int) -> void:
	for y in RASTER:
		for x in RASTER:
			var i := (y * RASTER + x) * 3
			var color := Color8(shown[i], shown[i + 1], shown[i + 2])
			var delta := Color8(
					mini(absi(int(shown[i]) - int(background[i])) * 8, 255),
					mini(absi(int(shown[i + 1]) - int(background[i + 1])) * 8, 255),
					mini(absi(int(shown[i + 2]) - int(background[i + 2])) * 8, 255))
			sheet.fill_rect(Rect2i(x0 + x * SCALE, y0 + y * SCALE, SCALE, SCALE), color)
			sheet.fill_rect(Rect2i(x0 + PICTURE + 12 + x * SCALE, y0 + y * SCALE, SCALE, SCALE), delta)
	for k in 5:
		var offset := k * 8 * SCALE
		for base in [x0, x0 + PICTURE + 12]:
			if offset < PICTURE:
				sheet.fill_rect(Rect2i(base + offset, y0, 1, PICTURE), Color8(10, 10, 14))
				sheet.fill_rect(Rect2i(base, y0 + offset, PICTURE, 1), Color8(10, 10, 14))


func _draw_text(sheet: Image, text: String, x: int, y: int, scale: int, color: Color) -> void:
	for ch in text:
		if GLYPHS.has(ch):
			var bits: String = GLYPHS[ch]
			for i in 15:
				if bits[i] == "1":
					sheet.fill_rect(Rect2i(x + (i % 3) * scale, y + (i / 3) * scale, scale, scale), color)
		x += 4 * scale
