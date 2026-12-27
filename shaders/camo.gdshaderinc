// Camos for the clothes (see Cosmetics): all of them in shades of the team color, so that nobody has to look for a
// name to know which side someone is on. Drawn on the paint sheet, so they stay put while the body moves.
#include "pattern.gdshaderinc"

uniform int camo = 0; // 0: none, 1 woodland, 2 digital, 3 flames, 4 galaxy

// Where on the clothes, in meters: the front of the body is in the first quarter of the sheet and the back in the
// second, both with 4 m across and 2 m from bottom to top.
vec2 camo_meters(vec2 uv) {
	return vec2(uv.x * 4.0, (1.0 - uv.y) * 2.0);
}

// Is this a piece of clothing that gets the camo? The top is where the team color always goes. Trousers come along,
// hats, shoes, belts and skin stay as they are.
float camo_cover(float kind, vec2 uv) {
	if (camo <= 0 || uv.x > 0.5) {
		return 0.0;
	}
	if (kind > 0.75) {
		return 1.0;
	}
	float height = (1.0 - uv.y) * 2.0;
	return kind < 0.25 && height > 0.13 && height < 0.93 ? 1.0 : 0.0;
}

// "team" is the team color in real brightness. Gives back the color there, and how much of it glows by itself.
vec3 camo_color(vec2 m, vec3 team, out float glow) {
	glow = 0.0;
	vec3 deep = team * 0.20 + vec3(0.004);
	vec3 dark = team * 0.45;
	vec3 mid = team * 0.90;
	vec3 pale = mix(team * 1.25, vec3(0.45, 0.40, 0.36), 0.32);
	if (camo == 1) { // woodland
		vec3 p = vec3(m * 7.0, 0.5);
		vec3 c = mid;
		c = mix(c, dark, smoothstep(0.50, 0.53, pt_blotch(p)));
		c = mix(c, pale, smoothstep(0.60, 0.63, pt_blotch(p + 19.0)));
		c = mix(c, deep, smoothstep(0.61, 0.64, pt_blotch(p * 1.2 + 47.0)));
		return c;
	}
	if (camo == 2) { // digital: little squares
		vec2 q = floor(m * 34.0);
		vec3 p = vec3(q / 34.0 * 8.0, 2.5);
		float a = pt_blotch(p) + (pt_hash(vec3(q, 1.0)) - 0.5) * 0.16;
		float b = pt_blotch(p + 31.0) + (pt_hash(vec3(q, 2.0)) - 0.5) * 0.16;
		vec3 c = a > 0.52 ? dark : mid;
		if (b > 0.60) {
			c = a > 0.52 ? deep : pale;
		}
		return c;
	}
	if (camo == 3) { // flames licking up from the hem of the top and the trousers
		float top = m.y > 0.92 ? 1.0 : 0.0;
		float up = top > 0.5 ? (m.y - 0.92) / 0.72 : (m.y - 0.13) / 0.80; // 0 at the bottom of the piece
		float sway = (pt_noise(vec3(m * vec2(9.0, 6.0), 4.0)) - 0.5) * 0.9;
		float across = m.x * 11.0 + sway * 1.1 + (up * 1.6) * sin(m.x * 23.0);
		float n = floor(across);
		float x = abs(fract(across) - 0.5) * 2.0;
		float tall = 0.35 + 0.55 * pt_hash(vec3(n, top, 3.0));
		float outer = tall * (1.0 - pow(x, 1.5)) + 0.14 + sway * 0.12;
		float inner = tall * 0.38 * (1.0 - pow(x, 1.2)) + 0.01 + sway * 0.08;
		float hot = smoothstep(-0.015, 0.015, inner - up);
		float flame = smoothstep(-0.015, 0.015, outer - up);
		vec3 c = team * 0.30 + vec3(0.003);
		c = mix(c, team * 1.45, flame);
		c = mix(c, mix(team * 1.6, vec3(0.85, 0.72, 0.55), 0.32), hot);
		glow = hot * 0.15;
		return c;
	}
	// galaxy: clouds of color in a dark sky, and stars
	vec3 c = team * 0.16 + vec3(0.003, 0.003, 0.006);
	float cloud = pt_blotch(vec3(m * 4.2, 7.0));
	c = mix(c, team * 0.85, smoothstep(0.42, 0.68, cloud));
	c = mix(c, mix(team, vec3(0.75, 0.62, 0.80), 0.28), smoothstep(0.64, 0.86, pt_blotch(vec3(m * 6.5, 23.0))) * 0.85);
	vec2 cell = floor(m * 55.0);
	vec2 at = vec2(pt_hash(vec3(cell, 5.0)), pt_hash(vec3(cell, 9.0))) * 0.6 + 0.2;
	float star = step(0.90, pt_hash(vec3(cell, 13.0))) * (1.0 - smoothstep(0.08, 0.24, length(fract(m * 55.0) - at)));
	c = mix(c, vec3(0.92, 0.90, 1.0), star);
	glow = star * 0.8 + smoothstep(0.55, 0.85, cloud) * 0.10;
	return c;
}
