shader_type canvas_item;
// A screen glitch for Level 4: random horizontal bands slide sideways and the colour channels split.
// `amount` 0 = off; Level4 kicks it up in short bursts and changes `seed` for new bands.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
uniform float seed = 0.0;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float band = floor(uv.y * 28.0);
	float r = rand(vec2(band, seed));
	uv.x += (r > 0.72 ? (r - 0.86) * 0.18 : 0.0) * amount;
	float split = 0.008 * amount;
	vec3 c = vec3(texture(screen, uv + vec2(split, 0.0)).r, texture(screen, uv).g,
		texture(screen, uv - vec2(split, 0.0)).b);
	if (rand(vec2(band, seed + 3.0)) > 0.97) {
		c = mix(c, vec3(1.0, 0.0, 0.86), 0.6 * amount);  // a stray magenta scanline
	}
	COLOR = vec4(c, 1.0);
}
