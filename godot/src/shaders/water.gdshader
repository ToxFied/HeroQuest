shader_type spatial;
render_mode cull_disabled;

// Water, coffee and lava. Drawn in chunky texels in world space so neighbouring squares join up.

uniform vec3 deep : source_color = vec3(0.05, 0.25, 0.4);
uniform vec3 light : source_color = vec3(0.55, 0.95, 1.0);
uniform float glow = 0.7;
uniform float pace = 1.0;
uniform float rough = 0.08;
uniform float lines = 0.0;  // 1 draws thin ripples instead of broad crests.
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = floor(at.xz * 32.0) / 32.0 * 4.0;
	float t = TIME * pace;
	p += vec2(sin(p.y * 1.7 + t * 0.7), cos(p.x * 1.5 - t * 0.6)) * 0.5;
	float w = sin(p.x * 2.1 + t * 1.3) + sin(p.y * 2.7 - t * 1.1) + sin((p.x + p.y) * 1.9 + t * 0.8);
	float crest = floor(smoothstep(0.6, 2.5, w) * 4.0) / 4.0;
	float ripple = step(abs(w - 0.9), 0.16) * 0.55 + step(2.35, w);
	float murk = floor(smoothstep(-2.4, 0.6, w) * 3.0) / 3.0;
	crest = mix(crest, ripple, lines);
	vec3 base = deep * mix(1.0, 0.45 + 0.55 * murk, lines);
	ALBEDO = mix(base, light, crest);
	EMISSION = mix(base * 0.6, light * 1.2, crest) * glow;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
}
