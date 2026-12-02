shader_type canvas_item;
render_mode blend_add;  // the text is light on black: it adds onto the stars behind it
// The scoreboard crawl: a tall texture of text laid on a plane that tilts away from the viewer.
// Every screen pixel below the horizon looks up where it lands on that plane (perspective-correct),
// so lines shrink and fade as they scroll off toward the horizon.

uniform sampler2D crawl_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform vec2 tex_size = vec2(900.0, 1500.0);
uniform float horizon = 105.0;     // screen y where the plane vanishes
uniform float bottom = 820.0;      // screen y of the plane's near edge (a little below the screen)
uniform float half_width = 640.0;  // half the text width on screen at that near edge
uniform float plane_scale = 560.0; // texture px per unit of depth
uniform float scroll = 0.0;        // texture px that have scrolled past the near edge
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 p = UV * screen_size;
	float raw = (p.y - horizon) / (bottom - horizon);
	float s = max(raw, 0.0005);
	float depth = 1.0 / s;
	float u = 0.5 + (p.x - screen_size.x * 0.5) / (2.0 * half_width * s);
	float v = (scroll - (depth - 1.0) * plane_scale) / tex_size.y;
	vec4 c = texture(crawl_tex, vec2(u, v));
	float inside = step(0.0, u) * step(u, 1.0) * step(0.0, v) * step(v, 1.0) * step(0.002, raw);
	float fade = smoothstep(0.015, 0.24, s);
	COLOR = vec4(c.rgb * tint.rgb * fade * inside * tint.a, 1.0);
}
