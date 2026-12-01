extends "res://tests/test_case.gd"
## The monitor shows the codec's output byte for byte, and the overlay classifies blocks
## exactly as the block scores and threshold do.

const POSITIONS: Array[Vector2] = [
	Vector2(176, 112), Vector2(200, 100), Vector2(336, 192), Vector2(300, 150),
	Vector2(360, 100), Vector2(250, 220), Vector2(400, 130), Vector2(420, 90),
	Vector2(290, 70), Vector2(330, 80), Vector2(380, 180), Vector2(340, 250),
	Vector2(160, 160), Vector2(272, 128), Vector2(336, 64), Vector2(368, 160),
	Vector2(304, 224), Vector2(240, 140), Vector2(320, 110), Vector2(390, 200),
]


func run() -> void:
	var sim := FloorSim.new(FloorLoader.load_floor("floor_00_test"), Balance.new())
	var monitor := MonitorPanel.new(sim.feeds[0])
	var input := SimInput.new()
	for i in POSITIONS.size():
		sim.pos = POSITIONS[i]
		input.crouch = i % 2 == 1
		for t in 12:
			sim.step(input)
		monitor.refresh()
		_check_upload(sim.feeds[0], monitor, i)
		_check_overlay(sim.feeds[0], monitor, i)
	monitor.free()
	_check_fail_freeze()


func _check_fail_freeze() -> void:
	var sim := FloorSim.new(FloorLoader.load_floor("floor_00_test"), Balance.new())
	sim.pos = Vector2(176, 112)
	var input := SimInput.new()
	var failed: SimEvent = null
	while sim.outcome == FloorSim.Outcome.RUNNING and sim.tick < 1200:
		for event in sim.step(input):
			if event.type == SimEvent.Type.FAILED:
				failed = event
	check(failed != null, "standing in view fails the floor by alarm")
	if failed == null:
		return
	var feed := sim.feeds[0]
	check_eq(failed.frame_rgb, feed.display_rgb, "the fail event keeps the last frame")
	check_eq(failed.frame_size, Vector2i(feed.width, feed.height), "the fail event keeps the frame size")
	check_eq(failed.block, feed.max_block, "the fail event keeps the strongest block")
	check(failed.block.x >= 0, "the strongest block is a real block")


func _check_upload(feed: CodecFeed, monitor: MonitorPanel, index: int) -> void:
	check_eq(monitor.last_image.get_data(), feed.display_rgb, "position %d: uploaded image equals codec output" % index)
	check_eq(monitor.last_image.get_size(), Vector2i(feed.width, feed.height), "position %d: image size" % index)


func _check_overlay(feed: CodecFeed, monitor: MonitorPanel, index: int) -> void:
	var limit := feed.threshold()
	var red := 0
	var amber := 0
	var green := 0
	for i in feed.block_scores.size():
		var block := Vector2i(i % feed.blocks_x(), i / feed.blocks_x())
		var score := feed.block_scores[i]
		var want := CodecFeed.Verdict.NONE
		if score >= limit:
			want = CodecFeed.Verdict.SENT
		elif score > 0.0:
			want = CodecFeed.Verdict.NOISE
		elif feed.player_blocks.has_point(block):
			want = CodecFeed.Verdict.DROPPED
		check_eq(monitor.overlay_verdicts[i], want, "position %d block %s verdict" % [index, block])
		red += int(want == CodecFeed.Verdict.SENT)
		amber += int(want == CodecFeed.Verdict.NOISE)
		green += int(want == CodecFeed.Verdict.DROPPED)
	check_eq(red > 0, feed.signal_value >= limit, "position %d: red blocks exist exactly when seen" % index)
	check(red + amber + green > 0 or feed.signal_value == 0.0, "position %d: a covered player is classified" % index)
