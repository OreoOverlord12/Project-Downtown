shader_type canvas_item;
// What you see after a concussion grenade: everything blurry, twice, and drifting.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// The same on every screen: measured in lines of a 1080 line picture.
	vec2 px = SCREEN_PIXEL_SIZE / (SCREEN_PIXEL_SIZE.y * 1080.0);
	vec2 apart = vec2(sin(TIME * 1.9), 0.45 * cos(TIME * 1.4)) * 20.0 * amount * px;
	float reach = 24.0 * amount;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 18; i++) {
		float a = float(i) * 2.39996;
		float d = sqrt((float(i) + 0.5) / 18.0) * reach;
		vec2 at = SCREEN_UV + vec2(cos(a), sin(a)) * d * px + (i % 2 == 0 ? apart : -apart);
		c += textureLod(screen, clamp(at, vec2(0.002), vec2(0.998)), 0.0).rgb;
	}
	c /= 18.0;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(grey), 0.55 * amount);
	vec2 q = SCREEN_UV * 2.0 - 1.0;
	c *= 1.0 - 0.55 * amount * smoothstep(0.35, 1.5, dot(q, q));
	COLOR = vec4(c, 1.0);
}
