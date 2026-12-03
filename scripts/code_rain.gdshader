shader_type canvas_item;
// Level 4's sky: columns of green glyph-blocks raining down on black (the station has no ceiling -
// nobody built one). Each column falls at its own speed with a fading trail and a bright head;
// every cell shows a random 3x5 block pattern that flickers.

uniform vec2 size = vec2(1280.0, 720.0);
uniform float cell = 16.0;
uniform float trail = 14.0;   // cells of fading tail behind each head
uniform vec4 color : source_color = vec4(0.25, 1.0, 0.45, 1.0);

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * size;
	vec2 id = floor(p / cell);
	float rows = size.y / cell + trail;
	float speed = 4.0 + rand(vec2(id.x, 3.0)) * 10.0;  // cells per second
	float head = mod(TIME * speed + rand(vec2(id.x, 9.0)) * rows, rows);
	float d = head - id.y;
	float lit = (d >= 0.0 && d < trail) ? 1.0 - d / trail : 0.0;
	vec2 local = fract(p / cell) * vec2(4.0, 6.0);
	vec2 bit = floor(local);
	float glyph = step(0.45, rand(bit + id * 7.0 + floor(TIME * (1.0 + rand(id) * 3.0))));
	glyph *= step(bit.x, 2.0) * step(bit.y, 4.0);  // a 3x5 block, the rest of the cell is gap
	float head_glow = step(d, 1.0) * step(0.0, d);
	vec3 c = mix(color.rgb, vec3(0.85, 1.0, 0.9), head_glow);
	COLOR = vec4(c * glyph * lit, 1.0);
}
