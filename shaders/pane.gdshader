shader_type spatial;
// Window glass that can crack and break. Every pane is one square, stretched to size.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform vec2 glass_far; // from here to there it stops being see-through
uniform vec3 sky_low : source_color = vec3(0.80, 0.87, 0.93);
uniform vec3 sky_high : source_color = vec3(0.42, 0.60, 0.85);
varying flat vec4 now; // where it was first hit (x, y), how bad it is (0 = new, 1 = nearly gone, 2 = broken), its own number
varying flat vec2 big; // its size in meters

float random(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// A zigzag line: how far the leftover pieces stick out of the frame.
float jagged(float along, float own) {
	along = along * 6.5 + own * 17.0;
	float n = floor(along);
	float a = random(n + own * 131.0);
	float b = random(n + 1.0 + own * 131.0);
	return mix(a * a * a, b * b * b, fract(along)) * 0.26 + 0.075;
}

void vertex() {
	now = INSTANCE_CUSTOM;
	big = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
}

void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) - 0.5) * big;
	float pixel = max(length(fwidth(p)) * 0.7, 0.0008);
	float white = 0.0; // crack lines and bright edges
	float there = 1.0; // 0 where the glass is gone
	float tint = 0.0; // every piece of cracked glass reflects a little differently
	if (now.z > 1.5) {
		// Only the corners and edges are left.
		vec2 side = big * 0.5 - abs(p);
		float most = min(big.x, big.y) * 0.32;
		float a = min(jagged(p.y, now.w + (p.x < 0.0 ? 0.0 : 0.31)), most);
		float b = min(jagged(p.x, now.w + (p.y < 0.0 ? 0.57 : 0.83)), most);
		float gap = min(side.x - a, side.y - b);
		// From further away the pieces would only blur into something that looks like glass.
		float near = 1.0 - smoothstep(16.0, 34.0, length(VERTEX));
		there = (1.0 - smoothstep(-pixel, pixel, gap)) * near;
		white = 0.75 * smoothstep(0.005 + pixel, 0.0, abs(gap + 0.004)) * near;
		tint = random(floor(p.x * 6.5) + floor(p.y * 6.5) * 7.0) - 0.5;
	} else if (now.z > 0.0) {
		vec2 q = p - (now.xy - 0.5) * big;
		float r = length(q);
		float reach = mix(0.22, 1.9, now.z);
		float spokes = 9.0 + floor(random(now.w * 3.7) * 6.0);
		float turn = atan(q.y, q.x) / TAU * spokes + now.w * 9.0;
		float bend = (random(floor(r * 9.0) + now.w * 5.0) - 0.5) * 0.22 * smoothstep(0.0, 0.3, r);
		float cell = floor(turn + bend);
		float own = random(mod(cell, spokes) + now.w * 41.0);
		float line = abs(fract(turn + bend) - 0.25 - own * 0.5) * r * TAU / spokes;
		float fade = 1.0 - smoothstep(reach * (0.35 + 0.65 * own), reach * (0.45 + 0.65 * own), r);
		white = fade * smoothstep(0.0025 + pixel, 0.0, line);
		// Rings that jump from one crack to the next.
		float ring = fract(pow(r, 0.8) * (4.5 + own * 2.0) + own * 3.0);
		white = max(white, fade * 0.8 * step(0.35, random(cell + floor(pow(r, 0.8) * 5.0) + now.w)) * smoothstep(0.03 + pixel * 6.0, 0.0, min(ring, 1.0 - ring)) * step(0.05, r));
		white = max(white, smoothstep(0.045, 0.02, r * (0.7 + 0.6 * own)));
		tint = (own - 0.5) * fade;
	}
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	n = normalize(n + vec3(tint * 0.22, tint * 0.13, 0.0));
	float edge = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	vec3 sky = mix(sky_low, sky_high, clamp(bounce.y * 1.5, 0.0, 1.0));
	// Soft streaks, like light on a real pane.
	float streak = smoothstep(0.35, 0.5, fract(bounce.x * 1.3 + bounce.y * 2.1 + 0.2)) * smoothstep(0.75, 0.55, fract(bounce.x * 1.3 + bounce.y * 2.1 + 0.2));
	float far = smoothstep(glass_far.x, glass_far.y, length(VERTEX));
	vec3 glass = sky * (0.85 + 0.35 * streak) * mix(1.0, 0.62, far);
	float cover = mix(clamp(0.07 + 0.62 * edge + 0.05 * streak + 0.10 * abs(tint), 0.0, 0.8), 0.97, far);
	glass = mix(glass, vec3(0.93, 0.97, 1.0), white * (1.0 - far));
	cover = max(cover, white * 0.85);
	// A hole is a hole, however far away: somebody could stand behind it. MapLook draws the rooms there.
	ALBEDO = glass;
	ALPHA = max(cover * there, white * 0.85);
}
