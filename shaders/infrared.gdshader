shader_type canvas_item;
// James's infrared scope: the world turns into a cold picture, and people (drawn in pure
// magenta while it's on) turn into hot orange shapes. Heads are drawn in violet and turn into
// a bright red. Nothing else in the city has such colors.

uniform vec2 lens_at = vec2(0.0); // where the glass of a red dot sight is, see people.gdshaderinc
uniform vec4 lens_turn = vec4(0.0);
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec2 p = SCREEN_UV - lens_at;
	vec2 q = abs(vec2(dot(lens_turn.xy, p), dot(lens_turn.zw, p)));
	if (max(q.x, q.y) >= 1.0) {
		discard;
	}
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float hot = smoothstep(0.12, 0.45, min(c.r, c.b) - c.g);
	float light = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 cold = mix(vec3(0.015, 0.03, 0.10), vec3(0.16, 0.42, 0.55), pow(light, 0.8));
	float heat = clamp(c.b, 0.0, 1.0);
	vec3 warm = mix(vec3(0.95, 0.28, 0.05), vec3(1.0, 0.95, 0.62), smoothstep(0.45, 1.0, heat));
	float line = 0.94 + 0.06 * sin(SCREEN_UV.y / SCREEN_PIXEL_SIZE.y * 1.6);
	vec3 picture = mix(cold * line, warm, hot);
	float head = smoothstep(0.03, 0.11, c.b - c.r) * smoothstep(0.10, 0.24, min(c.r, c.b) - c.g);
	COLOR = vec4(mix(picture, mix(vec3(0.86, 0.0, 0.02), vec3(1.0, 0.16, 0.10), smoothstep(0.45, 1.0, heat)), head), 1.0);
}
