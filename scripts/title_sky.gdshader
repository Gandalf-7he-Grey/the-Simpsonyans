shader_type canvas_item;
// Title-card night sky: deep blue with slow, wavy diagonal streaks and a soft vignette.

uniform vec4 base_color : source_color = vec4(0.14, 0.14, 0.45, 1.0);
uniform vec4 streak_color : source_color = vec4(0.07, 0.07, 0.27, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.22, 0.23, 0.6, 1.0);

void fragment() {
	vec2 p = UV * vec2(16.0 / 9.0, 1.0);
	float t = TIME * 0.04;
	// streaks drift gently down to the right and ripple along their length
	float v = p.y - p.x * 0.16 + 0.04 * sin(p.x * 2.6 + t * 5.0) + 0.02 * sin(p.x * 7.0 - t * 3.0);
	float bands = sin(v * 24.0 + sin(p.x * 1.4 + t) * 1.8);
	float wide = sin(v * 9.0 - p.x * 0.9 + 1.3);
	float dark = smoothstep(0.25, 0.95, bands) * 0.55 + smoothstep(0.35, 1.0, wide) * 0.45;
	vec3 color = mix(base_color.rgb, streak_color.rgb, dark);
	color = mix(color, sheen_color.rgb, smoothstep(0.75, 1.0, -bands) * 0.35);
	color *= 1.0 - distance(UV, vec2(0.5)) * 0.4;
	COLOR = vec4(color, 1.0);
}
