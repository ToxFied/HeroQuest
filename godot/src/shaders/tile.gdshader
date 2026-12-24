shader_type spatial;
render_mode cull_back;

// Pixel textures in 3D: crisp texels with antialiased edges at any zoom.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float bump = 1.0;
uniform float rough = 0.85;
uniform float shine = 0.0;
uniform float glow = 0.0;
uniform vec2 repeat = vec2(1.0);
uniform vec2 shift = vec2(0.0);
uniform bool cutout = false;

vec2 crisp(vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 cell = floor(p) + 0.5;
	vec2 width = max(fwidth(p), vec2(0.0001));
	return (cell + clamp((p - cell) / width, -0.5, 0.5)) / size;
}

void fragment() {
	vec2 size = vec2(textureSize(albedo_map, 0));
	vec2 uv = UV * repeat + shift;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 q = crisp(uv, size);
	vec4 c = textureGrad(albedo_map, q, dx, dy);
	ALBEDO = c.rgb * tint;
	NORMAL_MAP = textureGrad(normal_map, q, dx, dy).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = rough;
	SPECULAR = shine;
	EMISSION = c.rgb * tint * glow;
	if (cutout) {
		ALPHA = c.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
}
