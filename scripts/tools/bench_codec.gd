extends SceneTree
## Codec timing: godot --headless --audio-driver Dummy -s scripts/tools/bench_codec.gd
## Prints background rebuild time and per-update time for a standing player on the
## largest camera (96x64 raster), swept across the whole rectangle.


func _initialize() -> void:
	var rows: Array[String] = ["##############"]
	for y in 8:
		rows.append("#" + ".".repeat(12) + "#")
	rows.append("##############")
	for surface in [".", "r"]:
		var def := FloorLoader.parse_dict({
			"id": "bench", "rows": _fill(rows, surface),
			"cameras": [{"id": "cam_a", "rect": [1, 1, 12, 8], "quality": 45}],
		})
		var balance := Balance.new()
		var feed := CodecFeed.new(def.cameras[0], FloorGrid.from_def(def), balance)
		var start := Time.get_ticks_usec()
		for i in 5:
			feed.rebuild_background(15 + i * 20)
		var rebuild_ms := (Time.get_ticks_usec() - start) / 5000.0
		var total := 0
		var worst := 0
		var count := 0
		var half := balance.player_size_stand * 0.5
		for quality in [15, 45, 85]:
			feed.rebuild_background(quality)
			for y in range(40, 8 * 32 + 8 * 4, 12):
				for x in range(40, 12 * 32 + 8 * 4, 12):
					var rect := Rasterizer.square_raster_rect(Vector2(x, y), half, balance.raster_scale)
					var t0 := Time.get_ticks_usec()
					feed.update(rect, true)
					var dt := Time.get_ticks_usec() - t0
					total += dt
					worst = maxi(worst, dt)
					count += 1
		print("surface %s: rebuild %.1f ms, update avg %.2f ms, worst %.2f ms (%d updates)" % [
			surface, rebuild_ms, total / 1000.0 / count, worst / 1000.0, count])
	quit()


func _fill(rows: Array[String], surface: String) -> Array[String]:
	var out: Array[String] = []
	for row in rows:
		out.append(row.replace(".", surface))
	return out
