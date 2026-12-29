shader_type sky;
#include "common.gdshaderinc"
// A clear blue afternoon with a few painted clouds.

uniform vec3 low : source_color = vec3(0.78, 0.86, 0.92);
uniform vec3 high : source_color = vec3(0.25, 0.47, 0.80);
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable, hint_default_black;
// Only on maps where people have been fighting for a while: something burns behind the houses.
uniform float smoke : hint_range(0.0, 1.0) = 0.0;
// Which way each column of smoke is, how wide it is at the bottom, how high it goes, and how far the wind carries it.
const vec4 FIRES[4] = vec4[4](
	vec4(0.62, 0.075, 0.66, 0.34), vec4(2.30, 0.050, 0.40, 0.20),
	vec4(-1.72, 0.090, 0.80, 0.42), vec4(-0.42, 0.045, 0.34, 0.17));

float spot(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4758.5);
}

float bumps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(spot(i), spot(i + vec2(1.0, 0.0)), f.x), mix(spot(i + vec2(0.0, 1.0)), spot(i + vec2(1.0, 1.0)), f.x), f.y);
}

float billow(vec2 p) {
	return bumps(p) * 0.52 + bumps(p * 2.03 + 17.0) * 0.28 + bumps(p * 4.1 + 5.0) * 0.20;
}

vec3 with_smoke(vec3 c, vec3 d) {
	float up = d.y / length(d.xz);
	c = mix(c, shown(vec3(0.64, 0.63, 0.62)), smoke * 0.34 * (1.0 - smoothstep(0.0, 0.42, up)));
	float way = atan(d.x, -d.z);
	for (int i = 0; i < 4; i++) {
		vec4 f = FIRES[i];
		float h = max(up / f.z, 0.0);
		if (h > 1.0) {
			continue;
		}
		float x = mod(way - f.x + PI, TAU) - PI - f.w * pow(h, 1.4);
		float side = abs(x) / (f.y * mix(0.40, 2.3, sqrt(h)));
		if (side > 1.0) {
			continue;
		}
		vec2 p = vec2(x * 1.5, up * 1.15 - TIME * 0.0045) / f.y + float(i) * 7.3;
		float n = billow(p);
		float lit = n - billow(p + vec2(0.30, 0.42)); // it's brighter where there's less of it towards the sun
		float a = smoothstep(0.0, 0.38, n + 0.80 * (1.0 - side * side) - 0.60) * (1.0 - smoothstep(0.40, 1.0, h));
		c = mix(c, shown(mix(vec3(0.045, 0.042, 0.042), vec3(0.42, 0.42, 0.44), clamp(h * 1.05 + lit * 1.3, 0.0, 1.0))), a * 0.95 * smoke);
	}
	return c;
}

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
	if (smoke > 0.0 && d.y > -0.06) {
		c = with_smoke(c, d);
	}
	COLOR = c;
}
