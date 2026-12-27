// The weapon skins (see Cosmetics). Drawn in the thing's own space, so they stick to it.
#include "pattern.gdshaderinc"

// "was" is the usual color there and "light_part" how light that surface is, which keeps the parts apart. Gives back
// the new color; may change the shine, and lit_up is light of its own.
vec3 skin_color(vec3 was, vec3 spot, float light_part, inout float shine, inout vec3 lit_up) {
	// Screws, rails and seams stay darker or lighter than what's around them.
	float detail = clamp(0.55 + 0.9 * sqrt(light_part), 0.60, 1.12);
	if (skin == 1) { // woodland
		vec3 p = spot * vec3(30.0, 30.0, 22.0);
		vec3 c = vec3(0.085, 0.100, 0.040);
		c = mix(c, vec3(0.022, 0.040, 0.014), smoothstep(0.50, 0.53, pt_blotch(p)));
		c = mix(c, vec3(0.230, 0.175, 0.085), smoothstep(0.60, 0.63, pt_blotch(p + 19.0)));
		c = mix(c, vec3(0.065, 0.035, 0.018), smoothstep(0.62, 0.65, pt_blotch(p * 1.3 + 47.0)));
		shine *= 0.4;
		return c * detail;
	}
	if (skin == 2) { // walnut, with the grain running along the barrel
		float bend = pt_noise(spot * vec3(45.0, 45.0, 9.0)) * 2.6 + pt_noise(spot * vec3(11.0, 11.0, 3.0)) * 3.5;
		float ring = fract((spot.y + spot.x * 0.6) * 55.0 + bend);
		float line = smoothstep(0.0, 0.30, ring) * (1.0 - smoothstep(0.40, 0.90, ring));
		vec3 c = mix(vec3(0.085, 0.034, 0.012), vec3(0.024, 0.009, 0.004), line);
		c = mix(c, vec3(0.135, 0.062, 0.022), smoothstep(0.55, 0.80, pt_noise(spot * vec3(30.0, 30.0, 6.0) + 9.0)) * 0.6);
		c *= 0.75 + 0.50 * pt_noise(spot * vec3(520.0, 520.0, 30.0));
		shine = max(shine, 0.65);
		return c * detail;
	}
	if (skin == 3) { // neon circuit: black board, green tracks
		vec2 q = vec2(spot.z, spot.y + spot.x * 0.7) * 70.0;
		vec2 cell = floor(q);
		vec2 f = fract(q) - 0.5;
		float way = pt_hash(vec3(cell, 4.0));
		float track = 0.0;
		if (way < 0.42) {
			track = 1.0 - smoothstep(0.07, 0.12, abs(f.y)); // along
		} else if (way < 0.62) {
			track = 1.0 - smoothstep(0.07, 0.12, abs(f.x)); // up and down
		} else if (way < 0.72) {
			track = 1.0 - smoothstep(0.07, 0.12, abs(f.x - f.y) * 0.7); // across
		}
		float dot_ = pt_hash(vec3(cell, 8.0)) > 0.78 ? 1.0 - smoothstep(0.16, 0.22, length(f)) : 0.0;
		float on = max(track, dot_);
		lit_up = vec3(0.01, 0.75, 0.22) * on * (0.75 + 0.25 * pt_noise(spot * 25.0));
		shine = max(shine, 0.5);
		return mix(vec3(0.010, 0.012, 0.014) * detail, vec3(0.02, 0.25, 0.09), on);
	}
	// gold, with fine wavy engraving
	float wave = sin(spot.z * 520.0 + sin((spot.y + spot.x) * 260.0) * 2.4);
	float groove = smoothstep(0.55, 0.85, wave) * smoothstep(0.42, 0.55, pt_noise(spot * vec3(30.0, 30.0, 16.0)));
	vec3 c = mix(vec3(0.46, 0.27, 0.045), vec3(0.20, 0.105, 0.015), groove);
	shine = 1.1;
	return c * clamp(detail, 0.75, 1.05);
}
