shader_type spatial;
// The creek, and pools. UV runs along it and across it, in meters, and COLOR.r says how deep it is. COLOR.g is 0 for a pool: its
// water is clear and blue, and stands still.
// How bright it is was worked out in advance for every corner, like for props.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"

uniform vec3 sky_low : source_color = vec3(0.80, 0.87, 0.93);
uniform vec3 sky_high : source_color = vec3(0.36, 0.55, 0.80);
uniform vec3 shallow : source_color = vec3(0.42, 0.52, 0.42);
uniform vec3 deep : source_color = vec3(0.13, 0.27, 0.27);
varying vec4 baked;
uniform vec3 pool_shallow : source_color = vec3(0.60, 0.90, 0.95);
uniform vec3 pool_deep : source_color = vec3(0.10, 0.52, 0.72);
varying float depth; // meters
varying float pool;

void vertex() {
	baked = vec4(unpack_light(CUSTOM1.rgb), CUSTOM1.a);
	depth = COLOR.r * COLOR.r * 2.0;
	pool = 1.0 - COLOR.g;
}

// Slope of a few small waves that all move downstream, at different speeds. None of them lines up with another.
vec2 slope(vec2 p, float t) {
	vec2 g = vec2(0.0);
	p += 0.42 * sin(p.yx * vec2(0.83, 1.31) + vec2(t * 0.21, -t * 0.17)) + 0.21 * sin(p.yx * vec2(2.9, 2.3) - t * 0.3);
	g += vec2(0.8, 0.55) * cos(dot(p, vec2(2.1, 1.7)) - t * 1.5);
	g += vec2(0.7, -0.80) * cos(dot(p, vec2(2.7, -3.6)) - t * 1.9 + 1.7);
	g += vec2(0.8, 1.00) * cos(dot(p, vec2(5.3, 6.1)) - t * 2.9 + 0.6);
	g += vec2(0.7, -0.45) * cos(dot(p, vec2(9.1, -5.7)) - t * 4.1 + 2.9);
	g += vec2(0.6, 0.65) * cos(dot(p, vec2(13.7, 11.9)) - t * 5.4 + 4.1);
	return g * 0.036;
}

void fragment() {
	// Calm from far away, or it would flicker. Livelier where it runs over the shallow spots.
	vec2 g = slope(UV, TIME) * smoothstep(46.0, 6.0, length(VERTEX)) * mix(1.5, 1.0, smoothstep(0.3, 1.2, depth)) * mix(1.0, 0.55, pool);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float up = clamp(dot(n, view), 0.0, 1.0);
	float edge = 0.04 + 0.96 * pow(1.0 - up, 4.0);
	vec3 bounce = reflect(-view, n);
	vec3 sky = mix(sky_low, sky_high, clamp(bounce.y * 1.4, 0.0, 1.0));
	float light = clamp(dot(baked.rgb, vec3(0.33)), 0.0, 1.6);
	// The longer the way through it, the less can be seen of the ground.
	float way = depth / max(up, 0.45);
	float body = 1.0 - exp(-way * mix(1.2, 0.42, pool));
	float shore = (1.0 - smoothstep(0.02, 0.10, depth + g.x * 0.7)) * (1.0 - pool);
	// Little flashes of sun where a wave happens to face the right way.
	float flash_ = pow(clamp(dot(bounce, normalize(vec3(0.38, 0.80, 0.62))), 0.0, 1.0), 600.0) * baked.a;
	vec3 under = mix(mix(shallow, deep, smoothstep(0.1, 1.5, depth)), mix(pool_shallow, pool_deep, smoothstep(0.4, 1.9, depth)), pool);
	vec3 color = mix(under * light, sky * light * 1.15, edge) + vec3(1.0, 0.95, 0.82) * flash_ * 1.6 + vec3(0.16) * shore * light;
	ALBEDO = shown(color);
	ALPHA = clamp(mix(body, 0.94, edge) + flash_, 0.0, 1.0) * smoothstep(0.0, 0.03, depth + 0.012);
}
