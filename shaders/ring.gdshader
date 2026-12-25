shader_type spatial;
// The soft green ring under a first aid kit.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float wave = fract(r - TIME * 0.25);
	float ring = smoothstep(0.09, 0.0, abs(r - 0.78)) + smoothstep(0.30, 0.0, abs(wave - 0.5)) * 0.25 * smoothstep(1.0, 0.5, r);
	ALBEDO = vec3(0.15, 0.95, 0.38) * ring * 0.55 * smoothstep(1.0, 0.85, r);
}
