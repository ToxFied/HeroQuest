shader_type canvas_item;

// Closes in from the edges in chunky squares. 0 is open, 1 is shut.

uniform float shut : hint_range(0.0, 1.0) = 1.0;

float bayer(vec2 p) {
	ivec2 c = ivec2(mod(p, 4.0));
	int grid[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(grid[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
	float square = max(4.0, floor(screen.y / 75.0));
	vec2 cell = floor(FRAGCOORD.xy / square);
	vec2 at = (cell + 0.5) * square / screen;
	float reach = 1.0 - distance(at, vec2(0.5)) / 0.7072;
	COLOR = vec4(0.0, 0.0, 0.0, step(reach * 0.75 + bayer(cell) * 0.25, shut * 1.02 - 0.01));
}
