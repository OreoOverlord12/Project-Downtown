shader_type canvas_item;
// Turns counts into colors: nothing at all stays clear, then violet, red, orange, yellow and
// almost white for the busiest spots.

vec3 heat(float v) {
	vec3 c = mix(vec3(0.24, 0.07, 0.46), vec3(0.74, 0.12, 0.38), smoothstep(0.05, 0.38, v));
	c = mix(c, vec3(0.96, 0.40, 0.12), smoothstep(0.34, 0.62, v));
	c = mix(c, vec3(1.0, 0.80, 0.22), smoothstep(0.58, 0.84, v));
	return mix(c, vec3(1.0, 0.98, 0.86), smoothstep(0.82, 1.0, v));
}

void fragment() {
	// A square is bigger than a pixel, so look around a little to hide the grid.
	vec2 px = TEXTURE_PIXEL_SIZE * 0.35;
	float v = texture(TEXTURE, UV).r * 0.4;
	v += (texture(TEXTURE, UV + px).r + texture(TEXTURE, UV - px).r + texture(TEXTURE, UV + vec2(px.x, -px.y)).r + texture(TEXTURE, UV - vec2(px.x, -px.y)).r) * 0.15;
	COLOR = vec4(heat(v), smoothstep(0.03, 0.46, v) * 0.9);
}
