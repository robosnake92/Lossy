extends "res://tests/test_case.gd"
## Codec primitives: tables, transform, round trips and zero residuals.


func run() -> void:
	_check_tables()
	_check_dct_round_trip()
	_check_subsample()
	_check_intra_round_trips()
	_check_zero_residual()


func _check_tables() -> void:
	var q50 := Codec.quant_table(Codec.LUMA_BASE, 50)
	var q100 := Codec.quant_table(Codec.LUMA_BASE, 100)
	var q1 := Codec.quant_table(Codec.LUMA_BASE, 1)
	var chroma50 := Codec.quant_table(Codec.CHROMA_BASE, 50)
	var same := true
	var ones := true
	var bounded := true
	for i in 64:
		same = same and q50[i] == Codec.LUMA_BASE[i] and chroma50[i] == Codec.CHROMA_BASE[i]
		ones = ones and q100[i] == 1.0
		bounded = bounded and q1[i] <= 255.0 and q1[i] >= 1.0
	check(same, "quality 50 equals the base tables")
	check(ones, "quality 100 quantizes with steps of 1")
	check(bounded, "quality 1 steps stay within 1-255")
	check_eq(Codec.luma_table(15)[0], Codec.quant_table(Codec.LUMA_BASE, 15)[0], "cached table matches")


func _check_dct_round_trip() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var block := PackedFloat32Array()
	block.resize(64)
	for i in 64:
		block[i] = rng.randf_range(-128.0, 127.0)
	var coef := PackedFloat32Array()
	coef.resize(64)
	var back := PackedFloat32Array()
	back.resize(64)
	Codec.fdct(block, 8, 0, 0, 0.0, coef)
	Codec.idct(coef, back, 8, 0, 0, 0.0)
	var worst := 0.0
	for i in 64:
		worst = maxf(worst, absf(back[i] - block[i]))
	check(worst < 1e-3, "DCT then IDCT reproduces the block (worst %s)" % worst)

	var flat := PackedFloat32Array()
	flat.resize(64)
	flat.fill(10.0)
	Codec.fdct(flat, 8, 0, 0, 0.0, coef)
	check_near(coef[0], 80.0, 1e-3, "orthonormal DC of a flat block is 8 x value")
	check_near(coef[1], 0.0, 1e-3, "flat block has no AC energy")


func _check_subsample() -> void:
	var plane := PackedFloat32Array([0.0, 4.0, 8.0, 12.0, 0.0, 4.0, 8.0, 12.0, 1.0, 1.0, 2.0, 2.0, 1.0, 1.0, 2.0, 2.0])
	var sub := Codec.subsample(plane, 4, 4, 2)
	check_eq(sub, PackedFloat32Array([2.0, 10.0, 1.0, 2.0]), "box average at 4:2:0")
	var up := Codec.upsample(sub, 2, 2, 2)
	check_eq(up.size(), 16, "upsample restores the plane size")
	check_eq(up[0], 2.0, "nearest neighbour repeats the sample")
	check_eq(up[3], 10.0, "nearest neighbour repeats the sample on the right")


func _intra_errors(quality: int, subsample: int) -> Dictionary:
	var def := FloorLoader.load_floor("floor_00_test")
	var balance := Balance.new()
	balance.chroma_subsample = subsample
	var feed := CodecFeed.new(def.cameras[0], FloorGrid.from_def(def), balance)
	feed.rebuild_background(quality)
	var original := Rasterizer.render_background(FloorGrid.from_def(def), feed.origin, feed.width, feed.height)
	var worst := 0
	var total := 0
	for i in original.size():
		var diff := absi(int(feed.display_rgb[i]) - int(original[i]))
		worst = maxi(worst, diff)
		total += diff
	return {"max": worst, "mean": float(total) / original.size()}


func _check_intra_round_trips() -> void:
	var lossless := _intra_errors(100, 1)
	check(lossless.max <= 3, "q100 round trip without chroma subsampling: max error %d" % lossless.max)
	# 4:2:0 averages the per-pixel terrazzo noise's chroma, so a few blue values drift further.
	var subsampled := _intra_errors(100, 2)
	check(subsampled.max <= 5, "q100 round trip at 4:2:0: max error %d" % subsampled.max)
	var low := _intra_errors(10, 2)
	check(low.mean > 2.0, "q10 loses detail: mean error %s" % low.mean)


func _check_zero_residual() -> void:
	var balance := Balance.new()
	balance.player_rgb = Surfaces.COLOR_A[Surfaces.index_of(Surfaces.RUG_GREY)]
	var feed := VerdictCases.make_feed("g", 45, balance)
	var shown := feed.display_rgb.duplicate()
	var signal_value := VerdictCases.score(feed, Rect2i(16, 16, 5, 5))
	check_eq(signal_value, 0.0, "a patch identical to the background scores exactly 0")
	check_eq(feed.display_rgb, shown, "and the monitor picture is unchanged")
