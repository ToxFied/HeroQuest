shader_type spatial;
render_mode specular_schlick_ggx;

// The table the dungeon stands on, fading into black.

uniform sampler2D planks : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 centre;
uniform float radius = 24.0;
uniform float strength = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = at.xz / 7.0;
	float fade = smoothstep(radius, radius * 0.35, distance(at, centre));
	ALBEDO = texture(planks, uv).rgb * vec3(0.30, 0.27, 0.30) * strength * fade;
	NORMAL_MAP = texture(normal_map, uv).rgb;
	NORMAL_MAP_DEPTH = 0.5;
	ROUGHNESS = 0.55;
	SPECULAR = 0.2 * fade;
}
