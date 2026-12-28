shader_type spatial;
// The creek: ankle-deep and always on its way. UV runs along it and across it, in meters.
// How bright it is was worked out in advance for every corner, like for props.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"

uniform vec3 sky_low : source_color = vec3(0.80, 0.87, 0.93);
uniform vec3 sky_high : source_color = vec3(0.36, 0.55, 0.80);
uniform vec3 deep : source_color = vec3(0.16, 0.25, 0.24);
varying vec4 baked;

void vertex() {
	baked = vec4(unpack_light(CUSTOM1.rgb), CUSTOM1.a);
}

// Slope of a few small waves that all move downstream, at different speeds. None of them lines up with another.
vec2 slope(vec2 p, float t) {
	vec2 g = vec2(0.0);
	p += 0.42 * sin(p.yx * vec2(0.83, 1.31) + vec2(t * 0.31, -t * 0.23)) + 0.21 * sin(p.yx * vec2(2.9, 2.3) - t * 0.4);
	g += vec2(0.8, 0.55) * cos(dot(p, vec2(2.1, 1.7)) - t * 2.1);
	g += vec2(0.7, -0.80) * cos(dot(p, vec2(2.7, -3.6)) - t * 2.7 + 1.7);
	g += vec2(0.8, 1.00) * cos(dot(p, vec2(5.3, 6.1)) - t * 4.1 + 0.6);
	g += vec2(0.7, -0.45) * cos(dot(p, vec2(9.1, -5.7)) - t * 5.6 + 2.9);
	g += vec2(0.6, 0.65) * cos(dot(p, vec2(13.7, 11.9)) - t * 7.3 + 4.1);
	return g * 0.036;
}

void fragment() {
	vec2 g = slope(UV, TIME) * smoothstep(46.0, 6.0, length(VERTEX)); // calm from far away, or it would flicker
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float up = clamp(dot(n, view), 0.0, 1.0);
	float edge = 0.04 + 0.96 * pow(1.0 - up, 4.0);
	vec3 bounce = reflect(-view, n);
	vec3 sky = mix(sky_low, sky_high, clamp(bounce.y * 1.4, 0.0, 1.0));
	float light = clamp(dot(baked.rgb, vec3(0.33)), 0.0, 1.6);
	float bank = smoothstep(2.6, 3.4, abs(UV.y) + g.x * 2.0);
	// Little flashes of sun where a wave happens to face the right way.
	float flash_ = pow(clamp(dot(bounce, normalize(vec3(0.38, 0.80, 0.62))), 0.0, 1.0), 600.0) * baked.a;
	vec3 color = mix(deep * light * 1.4, sky * light * 1.15, edge) + vec3(1.0, 0.95, 0.82) * flash_ * 1.6 + vec3(0.10) * bank * light;
	ALBEDO = shown(color);
	ALPHA = clamp(mix(0.42, 0.92, edge) + flash_ + bank * 0.10, 0.0, 1.0);
}
