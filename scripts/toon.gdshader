shader_type canvas_item;
// Recolours one skin tone to cartoon yellow (keeping its shading) and adds a hit-flash
// (white by default; the boss flashes green when Xorowats heals him).

uniform vec4 skin_color : source_color = vec4(0.75, 0.47, 0.35, 1.0);
uniform bool recolor_skin = false;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

const vec3 YELLOW = vec3(1.0, 0.84, 0.08);
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

void fragment() {
	vec4 c = COLOR;
	if (recolor_skin) {
		float d = distance(c.rgb, skin_color.rgb);
		float shade = clamp(dot(c.rgb, LUMA) / max(dot(skin_color.rgb, LUMA), 0.01), 0.55, 1.15);
		c.rgb = mix(c.rgb, YELLOW * shade, 1.0 - smoothstep(0.10, 0.17, d));
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	COLOR = c;
}
