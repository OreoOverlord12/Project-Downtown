shader_type spatial;
// Thin smoke that still rises from what burned a while ago. A card that stands upright and turns towards the
// camera; its size is the size of the node.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
#include "common.gdshaderinc"

uniform float strength = 0.46;
uniform float number = 0.0; // so that no two of them look the same
const vec3 WIND = vec3(0.30, 0.0, -0.16);
varying float seen;
varying float tall;

float spot(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4758.5);
}

float bumps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(spot(i), spot(i + vec2(1.0, 0.0)), f.x), mix(spot(i + vec2(0.0, 1.0)), spot(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 to = CAMERA_POSITION_WORLD - at;
	to.y = 0.0;
	seen = smoothstep(1.2, 5.0, length(to));
	to = normalize(to + vec3(0.0001, 0.0, 0.0));
	float up = VERTEX.y;
	VERTEX = at + vec3(to.z, 0.0, -to.x) * VERTEX.x * size.x * mix(0.55, 2.3, sqrt(up)) + vec3(0.0, up * size.y, 0.0) + WIND * size.y * pow(up, 1.7);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	tall = size.y / size.x;
}

void fragment() {
	float up = 1.0 - UV.y;
	float rises = UV.y * tall + TIME * 0.40 + number * 3.7;
	float bent = (bumps(vec2(rises * 0.55, number * 4.0)) - 0.5) * 1.7 * smoothstep(0.0, 0.45, up); // it never goes straight up
	float x = (UV.x * 2.0 - 1.0) * 1.7 + bent;
	vec2 p = vec2(x * 1.1 + number * 5.1, rises * 0.95);
	float n = bumps(p) * 0.58 + bumps(p * 2.4 + 9.0) * 0.42;
	float middle = max(1.0 - x * x, 0.0);
	float a = smoothstep(0.22, 0.86, n + 0.62 * middle - 0.36) * sqrt(middle) * smoothstep(0.0, 0.16, up) * (1.0 - smoothstep(0.28, 1.0, up));
	ALBEDO = shown(vec3(0.20, 0.20, 0.21) * mix(0.5, 1.7, up));
	ALPHA = a * strength * seen;
}
