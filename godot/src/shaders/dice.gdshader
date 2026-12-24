shader_type spatial;
// Dice faces are drawn in black and white. Each set swaps in its own two colours.

uniform sampler2D face : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 paper : source_color = vec3(1.0);
uniform vec3 ink : source_color = vec3(0.0);
uniform float shine = 0.0;
uniform float metal = 0.0;
uniform float dim = 1.0;

void fragment() {
	vec3 drawn = texture(face, UV).rgb;
	float light = smoothstep(0.12, 0.8, dot(drawn, vec3(0.333)));
	ALBEDO = mix(ink, paper, light) * dim;
	EMISSION = ink * (1.0 - light) * shine * dim;
	METALLIC = metal * light;
	ROUGHNESS = mix(0.35, 0.28, metal);
	SPECULAR = 0.5;
}
