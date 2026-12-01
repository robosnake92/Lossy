shader_type canvas_item;
// Cosmetic only: darkens every third screen row, adds a faint vignette and, while `tear` is
// above zero, shifts bands of rows sideways by up to `tear` screen pixels.
// `feed_px` is the feed's on-screen size, so one raster pixel spans three rows.

uniform vec2 feed_px = vec2(288.0, 192.0);
uniform float scanline_strength = 0.12;
uniform float vignette_strength = 0.06;
uniform float tear = 0.0;

void fragment() {
	float row = floor(UV.y * feed_px.y);
	float band = floor(row / 12.0);
	float offset = (fract(sin(band * 12.9898) * 43758.5453) - 0.5) * 2.0 * tear;
	vec4 base = texture(TEXTURE, vec2(clamp(UV.x + offset / feed_px.x, 0.0, 1.0), UV.y));
	float scan = mod(row, 3.0) > 1.5 ? 1.0 - scanline_strength : 1.0;
	vec2 centred = UV * 2.0 - 1.0;
	float vignette = 1.0 - vignette_strength * clamp(dot(centred, centred) * 0.5, 0.0, 1.0);
	COLOR = vec4(base.rgb * scan * vignette, base.a);
}
