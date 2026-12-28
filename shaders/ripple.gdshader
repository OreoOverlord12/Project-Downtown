shader_type spatial;
// Rings that run outward on the water, seen from above. INSTANCE_CUSTOM: age 0..1, strength, light.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
varying flat vec4 ring;

void vertex() {
	ring = INSTANCE_CUSTOM;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float front = 0.10 + 0.80 * ring.x;
	float width = 0.05 + 0.05 * ring.x;
	float a = exp(-pow((r - front) / width, 2.0)) + 0.55 * exp(-pow((r - front + 0.21) / width, 2.0)) * step(0.22, front);
	ALBEDO = shown(vec3(0.80, 0.89, 0.92) * ring.z);
	ALPHA = clamp(a * (1.0 - smoothstep(0.88, 1.0, r)) * pow(1.0 - ring.x, 1.5) * ring.y, 0.0, 1.0);
}
