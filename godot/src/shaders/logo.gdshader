shader_type canvas_item;

// Gold leaf in hard bands, lit from above. Only touches the letters' own colour.

uniform float top = 60.0;
uniform float bottom = 150.0;
varying float at;

void vertex() {
	at = VERTEX.y;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
	if (COLOR.r > 0.9 && COLOR.g > 0.6 && COLOR.b < 0.6) {
		float t = floor(clamp((at - top) / (bottom - top), 0.0, 1.0) * 6.0) / 6.0;
		COLOR.rgb = mix(vec3(1.0, 0.93, 0.62), vec3(0.88, 0.42, 0.1), t);
	}
}
