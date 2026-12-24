shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

// Marks a square. Sides shared with another marked square are left open, and the
// colour gathers along the closed ones.

instance uniform vec4 colour : source_color = vec4(1.0);
instance uniform vec4 sides = vec4(1.0);  // left, right, top, bottom
instance uniform float fill = 0.12;
instance uniform float beat = 0.0;
instance uniform float hatch = 0.0;

void fragment() {
	vec2 cell = floor(UV * 32.0);
	vec2 p = (cell + 0.5) / 32.0;
	vec4 near = vec4(p.x, 1.0 - p.x, p.y, 1.0 - p.y);
	vec4 open = (1.0 - sides) * 2.0;
	near += open;
	float d = min(min(near.x, near.y), min(near.z, near.w));
	float line = step(d, 1.0 / 32.0);
	float shade = floor(clamp(1.0 - d * 4.0, 0.0, 1.0) * 4.0) / 4.0;
	float moving = step(0.5, fract((p.x + p.y) * 4.0 - TIME * 0.6)) * beat;
	float still = step(mod(cell.x + cell.y, 8.0), 1.5) * hatch;
	float a = max(line * 0.85, fill + shade * 0.16 + moving * 0.3);
	a = max(a, still);
	ALBEDO = colour.rgb * (1.0 + line * 0.35);
	ALPHA = a * colour.a;
}
