shader_type canvas_item;
// The same colours as dice.gdshader, for a die drawn flat in a menu.

uniform vec3 paper : source_color = vec3(1.0);
uniform vec3 ink : source_color = vec3(0.0);

void fragment() {
	float light = smoothstep(0.12, 0.8, dot(texture(TEXTURE, UV).rgb, vec3(0.333)));
	COLOR = vec4(mix(ink, paper, light), 1.0);
}
