shader_type spatial;
// Window glass: mostly clear, with the sky reflected at a low angle.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform vec2 glass_far; // from here to there it stops being see-through
uniform vec3 sky_low : source_color = vec3(0.80, 0.87, 0.93);
uniform vec3 sky_high : source_color = vec3(0.42, 0.60, 0.85);

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float edge = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	vec3 sky = mix(sky_low, sky_high, clamp(bounce.y * 1.5, 0.0, 1.0));
	// Soft streaks, like light on a real pane.
	float streak = smoothstep(0.35, 0.5, fract(bounce.x * 1.3 + bounce.y * 2.1 + 0.2)) * smoothstep(0.75, 0.55, fract(bounce.x * 1.3 + bounce.y * 2.1 + 0.2));
	ALBEDO = sky * (0.85 + 0.35 * streak);
	float far = smoothstep(glass_far.x, glass_far.y, length(VERTEX));
	ALBEDO *= mix(1.0, 0.62, far);
	ALPHA = mix(clamp(0.07 + 0.62 * edge + 0.05 * streak, 0.0, 0.8), 0.97, far);
}
