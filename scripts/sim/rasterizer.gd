class_name Rasterizer
extends RefCounted
## Maps world geometry onto the raster grid cameras sample.


## Raster pixels whose centre lies inside the square of half-size `half`
## around `center` (world px). Returns the half-open pixel rectangle.
static func square_raster_rect(center: Vector2, half: float, scale: int) -> Rect2i:
	var s := float(scale)
	var x0 := ceili((center.x - half) / s - 0.5)
	var y0 := ceili((center.y - half) / s - 0.5)
	var x1 := ceili((center.x + half) / s - 0.5)
	var y1 := ceili((center.y + half) / s - 0.5)
	return Rect2i(x0, y0, x1 - x0, y1 - y0)


## RGB8 bytes (row-major, 3 per pixel) of the static scene over the raster rectangle
## starting at `origin` (world raster coordinates), `w` x `h` pixels.
static func render_background(grid: FloorGrid, origin: Vector2i, w: int, h: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w * h * 3)
	var at := 0
	for y in h:
		for x in w:
			var c := grid.raster_color(origin.x + x, origin.y + y)
			out[at] = roundi(c.r * 255.0)
			out[at + 1] = roundi(c.g * 255.0)
			out[at + 2] = roundi(c.b * 255.0)
			at += 3
	return out
