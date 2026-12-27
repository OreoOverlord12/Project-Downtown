shader_type spatial;
// The wires of a chain-link fence, drawn as lines so that they stay clean from near and far. When
// somebody battered it, it bulges, and then it tears open in the middle.
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_never, shadows_disabled;
#include "people.gdshaderinc"

uniform float bad = 0.0; // 0 = like new, 1 = bulging, 2 = torn
uniform float way = 1.0; // the side it bulges to, and how much
const float CELL = 0.062; // meters from wire to wire
const float WIRE = 0.052; // half as thick, in cells

void vertex() {
	// UV goes from 0 to 1, UV2 is in meters.
	float middle = sin(UV.x * PI) * sin(UV.y * PI);
	VERTEX.z += way * bad * (0.10 * middle + 0.035 * sin(UV2.x * 5.0 + UV2.y * 3.0) * middle);
	air_spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(0.0, 0.1, 0.0);
}

float wire(float q) {
	float one = max(fwidth(q), 0.0001);
	float d = abs(fract(q - 0.5) - 0.5);
	float sharp = clamp((WIRE + one * 0.6 - d) / one, 0.0, 1.0);
	return mix(sharp, WIRE * 2.0, smoothstep(0.35, 0.9, one)); // too small to see: an even haze
}

void fragment() {
	vec2 p = UV2 / CELL;
	float a = 1.0 - (1.0 - wire(p.x + p.y)) * (1.0 - wire(p.x - p.y));
	vec2 hole = (UV - vec2(0.52, 0.55)) * vec2(1.0, 1.15);
	float angle = atan(hole.y, hole.x);
	float edge = 0.17 + 0.03 * sin(angle * 7.0) + 0.02 * sin(angle * 13.0 + 1.0);
	a *= mix(1.0, smoothstep(edge, edge + 0.02, length(hole)), step(1.5, bad));
	float sun;
	vec3 light = air_at(NORMAL, INV_VIEW_MATRIX, sun);
	vec3 steel = vec3(0.27, 0.285, 0.30);
	ALBEDO = shown(steel);
	EMISSION = shown(steel * light);
	ALPHA = a * 0.9;
	sun_and_shine = vec2(sun, 0.3);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Thin round wires get some light from every side.
		DIFFUSE_LIGHT += LIGHT_COLOR * (0.35 + 0.35 * abs(dot(NORMAL, LIGHT))) * min(ATTENUATION, sun_and_shine.x) / PI;
	}
}
