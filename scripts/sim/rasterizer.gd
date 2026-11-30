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
