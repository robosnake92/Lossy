class_name OverlayPaint
extends RefCounted
## Block-verdict tints shared by the monitors and the world floor: sent blocks are
## filled, noise blocks hatched and dropped blocks outlined.

const SENT_COLOR := Color8(255, 70, 70)
const NOISE_COLOR := Color8(255, 180, 60)
const DROPPED_COLOR := Color8(80, 230, 140)


## Draws one block's tint into `rect` on `canvas`, which must be inside its draw callback.
static func draw_block(canvas: CanvasItem, rect: Rect2, verdict: int, alpha: float,
		hatch_gap: float, line_width: float) -> void:
	match verdict:
		CodecFeed.Verdict.SENT:
			canvas.draw_rect(rect, Color(SENT_COLOR, alpha))
		CodecFeed.Verdict.NOISE:
			_draw_hatch(canvas, rect, Color(NOISE_COLOR, alpha), hatch_gap, line_width)
		CodecFeed.Verdict.DROPPED:
			canvas.draw_rect(rect.grow(-line_width), Color(DROPPED_COLOR, maxf(alpha, 0.6)), false, line_width)


static func _draw_hatch(canvas: CanvasItem, rect: Rect2, color: Color, gap: float, width: float) -> void:
	var side := rect.size.x
	var offset := gap
	while offset < side * 2.0:
		var from := Vector2(minf(offset, side), maxf(offset - side, 0.0))
		var to := Vector2(maxf(offset - side, 0.0), minf(offset, side))
		canvas.draw_line(rect.position + from, rect.position + to, color, width)
		offset += gap
