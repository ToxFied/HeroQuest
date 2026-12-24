shader_type spatial;
render_mode cull_disabled;

// A pixel-art sprite that faces the camera, stands in the world for depth and
// shadows, and is lit through its own normal map.

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform sampler2D normals : filter_nearest, repeat_disable;
uniform int frames = 19;
uniform int frame = 0;
uniform bool flip = false;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge : source_color = vec4(0.0);
uniform float glow_energy = 3.0;
uniform float own_light = 0.27;
uniform float upright = 0.0;

void vertex() {
	mat4 to_world = MAIN_CAM_INV_VIEW_MATRIX;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 grow = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 right = normalize(to_world[0].xyz);
	vec3 up = normalize(mix(to_world[1].xyz, vec3(0.0, 1.0, 0.0), upright));
	vec3 at = origin + right * VERTEX.x * grow.x + up * VERTEX.y * grow.y;
	vec3 standing = origin + right * VERTEX.x * grow.x + vec3(0.0, VERTEX.y * grow.y, 0.0);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	vec4 depth = PROJECTION_MATRIX * VIEW_MATRIX * vec4(standing, 1.0);
	// Keep the picture facing the camera but take depth from an upright card.
	if (!IN_SHADOW_PASS) {
		clip.z = depth.z / depth.w * clip.w;
	}
	POSITION = clip;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	vec2 size = vec2(textureSize(sheet, 0));
	float w = size.x / float(frames);
	vec2 local = vec2(flip ? 1.0 - UV.x : UV.x, UV.y) * vec2(w, size.y);
	vec2 cell = floor(local) + 0.5;
	vec2 width = max(fwidth(local), vec2(0.0001));
	vec2 p = cell + clamp((local - cell) / width, -0.5, 0.5);
	p.x = clamp(p.x, 0.5, w - 0.5);
	vec2 offset = vec2(float(frame) * w, 0.0);
	vec4 c = texture(sheet, (p + offset) / size);
	vec4 n = texture(normals, (cell + offset) / size);
	float solid = c.a;
	if (edge.a > 0.0 && solid < 0.5) {
		float near = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 d = i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(-1.0, 0.0) : i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0);
			vec2 q = cell + d;
			if (q.x > 0.0 && q.x < w && q.y > 0.0 && q.y < size.y) {
				near = max(near, texelFetch(sheet, ivec2(q + offset), 0).a);
			}
		}
		if (near > 0.5) {
			c = vec4(edge.rgb, 1.0);
			n = vec4(0.5, 0.5, 1.0, 1.0);
		}
	}
	if (c.a < 0.5) {
		discard;
	}
	float noise = hash(cell + float(frames));
	if (noise < dissolve) {
		discard;
	}
	if (fade > 0.0 && hash(cell * 1.7 + 3.0) < fade) {
		discard;
	}
	vec2 xy = n.rg * 2.0 - 1.0;
	xy.x *= flip ? -1.0 : 1.0;
	NORMAL = normalize(vec3(xy * 0.85, 0.75));
	vec3 base = c.rgb / max(c.a, 0.001) * tint;
	ALBEDO = mix(base, flash.rgb, flash.a);
	EMISSION = base * own_light + base * n.b * glow_energy + flash.rgb * flash.a * 0.8;
	EMISSION += vec3(1.0, 0.5, 0.15) * step(noise, dissolve + 0.12) * step(0.001, dissolve) * 3.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
	RIM = 0.0;
}
