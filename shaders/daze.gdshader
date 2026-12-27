shader_type canvas_item;
// What you see after a concussion grenade: nearly nothing but white, with soft shapes of what is big or dark. The white
// goes away first, and then everything is still blurry and drifting for a moment.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0; // of the blur
uniform float white : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// The same on every screen: measured in lines of a 1080 line picture.
	float lines = 1.0 / SCREEN_PIXEL_SIZE.y;
	vec2 px = SCREEN_PIXEL_SIZE * lines / 1080.0;
	vec2 apart = vec2(sin(TIME * 1.9), 0.45 * cos(TIME * 1.4)) * 26.0 * amount * px;
	float reach = mix(30.0, 92.0, white) * amount;
	// Smaller copies of the picture are blurry already, so a few looks into them are enough.
	float copy = log2(max(reach * 0.42 * lines / 1080.0, 1.0));
	vec3 c = vec3(0.0);
	for (int i = 0; i < 18; i++) {
		float a = float(i) * 2.39996;
		float d = sqrt((float(i) + 0.5) / 18.0) * reach;
		vec2 at = SCREEN_UV + vec2(cos(a), sin(a)) * d * px + (i % 2 == 0 ? apart : -apart);
		c += textureLod(screen, clamp(at, vec2(0.002), vec2(0.998)), copy).rgb;
	}
	c /= 18.0;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(grey), 0.55 * amount);
	vec2 q = SCREEN_UV * 2.0 - 1.0;
	c *= 1.0 - 0.45 * amount * (1.0 - white) * smoothstep(0.35, 1.5, dot(q, q));
	c = mix(c, vec3(0.965, 0.970, 0.980), 0.86 * white);
	COLOR = vec4(c, 1.0);
}
