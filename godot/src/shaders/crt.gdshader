shader_type canvas_item;
// An old monitor: bent glass, scanlines and a little glow around the letters.

uniform vec2 size = vec2(1600.0, 900.0);

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	c *= 1.0 + dot(c.yx * c.yx, vec2(0.018, 0.026));
	vec2 uv = c * 0.5 + 0.5;
	vec2 px = 1.0 / size;
	vec3 light = texture(TEXTURE, uv).rgb;
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		glow += texture(TEXTURE, uv + vec2(cos(a), sin(a)) * px * 3.0).rgb;
		glow += texture(TEXTURE, uv + vec2(cos(a), sin(a)) * px * 7.0).rgb * 0.5;
	}
	light += glow * 0.045;
	light *= 0.86 + 0.14 * cos(uv.y * size.y * 2.0944);
	light += vec3(0.008, 0.02, 0.012);
	light *= 1.0 - 0.28 * dot(c, c) * 0.5;
	vec2 edge = smoothstep(vec2(0.0), px * 2.0, uv) * smoothstep(vec2(0.0), px * 2.0, 1.0 - uv);
	COLOR = vec4(light * edge.x * edge.y, 1.0);
}
