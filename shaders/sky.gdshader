shader_type sky;
// A clear blue afternoon with a few painted clouds.

uniform vec3 low : source_color = vec3(0.78, 0.86, 0.92);
uniform vec3 high : source_color = vec3(0.25, 0.47, 0.80);
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable, hint_default_black;

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(low, high, pow(up, 0.55));
	if (LIGHT0_ENABLED) {
		float g = max(dot(d, LIGHT0_DIRECTION), 0.0);
		c += vec3(1.0, 0.86, 0.62) * (pow(g, 900.0) * 6.0 + pow(g, 24.0) * 0.16 + pow(g, 4.0) * 0.05);
	}
	if (d.y > 0.015) {
		vec2 uv = d.xz / (d.y + 0.16) * 0.16 + vec2(TIME * 0.0006, 0.0);
		vec4 k = texture(clouds, uv);
		float fade = smoothstep(0.015, 0.22, d.y);
		c = mix(c, k.rgb * 1.08, k.a * fade);
	}
	COLOR = c;
}
