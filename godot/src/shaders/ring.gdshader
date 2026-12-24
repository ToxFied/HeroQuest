shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 colour : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float t = 0.0;

void fragment() {
	float d = distance(UV, vec2(0.5)) * 2.0;
	float r = pow(t, 0.5);
	float band = smoothstep(r - 0.22, r, d) * (1.0 - smoothstep(r, r + 0.03, d));
	ALBEDO = colour.rgb * 2.5;
	ALPHA = band * (1.0 - t) * colour.a;
}
