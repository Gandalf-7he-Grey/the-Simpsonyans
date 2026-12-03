shader_type canvas_item;
// Premultiplied alpha: the text (light on black) goes out with alpha 0, so it ADDS onto the stars
// behind it; the video goes out with alpha 1, so it covers what is behind it.
render_mode blend_premul_alpha;
// The scoreboard crawl: a tall texture of text laid on a plane that tilts away from the viewer.
// Every screen pixel below the horizon looks up where it lands on that plane (perspective-correct),
// so lines shrink and fade as they scroll off toward the horizon. A video can ride on the same
// plane (video_rect, in texture px - it may lie past the end of the text).

uniform sampler2D crawl_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D video_tex : filter_linear, repeat_disable;
uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform vec2 tex_size = vec2(900.0, 1500.0);
uniform float horizon = 60.0;      // screen y where the plane vanishes
uniform float bottom = 820.0;      // screen y of the plane's near edge (a little below the screen)
uniform float half_width = 640.0;  // half the text width on screen at that near edge
uniform float plane_scale = 560.0; // texture px per unit of depth
uniform float scroll = 0.0;        // texture px that have scrolled past the near edge
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 video_rect = vec4(0.0); // x, y, width, height in texture px (width 0: no video)
uniform float video_alpha = 1.0;

void fragment() {
	vec2 p = UV * screen_size;
	float raw = (p.y - horizon) / (bottom - horizon);
	float s = max(raw, 0.0005);
	float depth = 1.0 / s;
	float u = 0.5 + (p.x - screen_size.x * 0.5) / (2.0 * half_width * s);
	float ty = scroll - (depth - 1.0) * plane_scale;  // texture px
	float v = ty / tex_size.y;
	vec4 c = texture(crawl_tex, vec2(u, v));
	float inside = step(0.0, u) * step(u, 1.0) * step(0.0, v) * step(v, 1.0) * step(0.002, raw);
	float fade = smoothstep(0.01, 0.2, s);
	vec3 text = c.rgb * tint.rgb * fade * inside * tint.a;
	vec2 vuv = (vec2(u * tex_size.x, ty) - video_rect.xy) / max(video_rect.zw, vec2(1.0));
	float vin = step(0.0, vuv.x) * step(vuv.x, 1.0) * step(0.0, vuv.y) * step(vuv.y, 1.0)
		* step(0.002, raw) * step(1.0, video_rect.z);
	float va = vin * fade * video_alpha;
	vec3 video = texture(video_tex, clamp(vuv, 0.0, 1.0)).rgb;
	COLOR = vec4(text + video * va, va);
}
