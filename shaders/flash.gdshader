shader_type spatial;
// The flash at the end of a barrel. Works for your own gun too, which has its own lens.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "held.gdshaderinc"

uniform bool held = false;
uniform float power = 1.0;

void vertex() {
	if (held) {
		PROJECTION_MATRIX = held_lens(PROJECTION_MATRIX);
		Z_CLIP_SCALE = 0.2;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float star = pow(abs(cos(a * 2.5)), 6.0) * 0.75 + 0.25;
	float core = exp(-r * r * 18.0) * 2.2;
	float rays = exp(-r * 5.0 / max(star, 0.15)) * star;
	vec3 c = mix(vec3(1.0, 0.45, 0.10), vec3(1.0, 0.92, 0.70), clamp(core + rays, 0.0, 1.0));
	ALBEDO = c * (core + rays * 1.6) * power * smoothstep(1.0, 0.7, r);
}
