shader_type canvas_item;
// The picture from the RC car's camera: more snow, torn lines and less color the worse the
// signal gets. At 1 there is nothing left but snow: from there on you drive from memory.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

float random(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float beat = floor(TIME * 24.0);
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float tall = 1.0 / SCREEN_PIXEL_SIZE.y;
	// Some lines slip sideways, more and further towards the end.
	float row = floor(SCREEN_UV.y * 150.0);
	float slip = random(vec2(row, beat));
	float band = smoothstep(0.75, 1.0, sin(SCREEN_UV.y * 5.0 - TIME * 2.3) * 0.5 + 0.5);
	vec2 uv = SCREEN_UV;
	uv.x += (random(vec2(row + 9.0, beat)) - 0.5) * (0.07 + 0.16 * amount) * amount * step(1.0 - amount * (0.12 + 0.55 * amount + 0.30 * band), slip);
	uv.x += sin(SCREEN_UV.y * 40.0 + TIME * 9.0) * 0.002 * amount;
	vec3 c = textureLod(screen, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), min(amount * 1.2, 1.0));
	// Snow in grains that look the same size on every screen.
	float grain = max(1.0, floor(tall / 360.0));
	float dots = random(floor(px / grain) + vec2(beat * 17.0, beat * 5.0));
	float cover = min(smoothstep(0.0, 1.0, amount) + band * 0.2 * amount, 1.0);
	c = mix(c, vec3(dots * dots * 1.05), cover);
	c *= 1.0 - 0.10 * amount * step(0.5, fract(px.y / (grain * 2.0)));
	COLOR = vec4(c, 1.0);
}
