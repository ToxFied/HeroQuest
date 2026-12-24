shader_type spatial;
render_mode depth_draw_never;

// A thin, uneven puddle: you see the floor through it, with a bright lip and one glint.

instance uniform float seed = 0.0;
uniform vec3 colour : source_color = vec3(0.10, 0.30, 0.42);

float edge(float a) {
	return 0.33 + 0.05 * sin(a * 2.0 + seed) + 0.035 * sin(a * 3.0 + seed * 2.3) + 0.02 * sin(a * 7.0 - seed);
}

float inside(vec2 p) {
	p.y *= 1.35;
	return edge(atan(p.y, p.x)) - length(p);
}

void fragment() {
	vec2 p = (floor(UV * 32.0) + 0.5) / 32.0 - 0.5;
	float d = inside(p);
	if (d < 0.0) {
		discard;
	}
	float step_of = 1.0 / 32.0;
	float below = inside(p + vec2(0.0, step_of));
	float above = inside(p - vec2(0.0, step_of));
	float lip = step(below, 0.0);
	float shade = step(above, 0.0);
	float wave = sin(p.x * 16.0 + p.y * 34.0 + TIME * 0.9 + seed);
	float glint = step(0.93, wave) * step(0.09, d);
	ALBEDO = mix(colour, vec3(0.75, 0.93, 1.0), max(lip * 0.6, glint * 0.7)) * (1.0 - shade * 0.7);
	EMISSION = vec3(0.6, 0.85, 1.0) * glint * 0.35;
	ALPHA = mix(0.55, 0.85, max(lip, max(shade, glint)));
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
}
