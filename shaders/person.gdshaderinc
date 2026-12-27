#include "people.gdshaderinc"
// A dressed person. The paint sheet says what the clothes look like; its see-through part
// says where the team color goes.

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 skin : source_color = vec4(0.80, 0.62, 0.50, 1.0);
#include "shirt.gdshaderinc"
#include "camo.gdshaderinc"
varying float kind;
varying float head; // 1 on the head and everything worn on it

void fragment() {
	vec4 s = texture(sheet, UV);
	vec3 c = real(s.rgb) * paint;
	float glows = 0.0;
	float covered = camo_cover(kind, UV);
	if (covered > 0.5) {
		// The seams and pockets of the outfit stay, in the camo's colors.
		float detail = kind > 0.75 ? clamp(dot(paint, vec3(0.333)) * 1.25, 0.30, 1.0) : 0.72;
		vec3 base = camo_color(camo_meters(UV), real(team_color.rgb), glows);
		c = real(s.rgb) * base * detail;
		if (kind > 0.75 && number >= 0) {
			c = mix(c, vec3(0.90, 0.88, 0.83) * detail, number_at(UV));
		}
	} else if (kind > 0.75) {
		c *= mix(vec3(1.0), real(team_color.rgb), s.a);
		if (number >= 0) {
			c = mix(c, vec3(0.90, 0.88, 0.83) * dot(paint, vec3(0.333)), number_at(UV));
		}
	} else if (kind > 0.25) {
		c *= real(skin.rgb);
	}
	if (!FRONT_FACING) {
		c *= 0.30; // inside a sleeve
	}
	float sun;
	vec3 light = air_at(NORMAL, INV_VIEW_MATRIX, sun);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 e = c * light + light * edge * 0.10 + c * glows * 0.55;
	if (shield > 0.0) {
		e += real(team_color.rgb) * (0.10 + 0.9 * edge) * shield;
	}
	ALBEDO = shown(c);
	EMISSION = shown(e);
	if (looks_hot(SCREEN_UV)) {
		// Pure magenta: the infrared filter turns this into a hot shape. Heads are more of a
		// violet, which it shows as bright red.
		float warm = 0.55 + 0.45 * clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO = vec3(0.0);
		EMISSION = vec3(head > 0.5 ? warm * 0.5 : warm, 0.0, warm);
		sun = 0.0;
	}
	sun_and_shine = vec2(sun, 0.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Slightly wrapped around, which looks softer on round shapes.
		DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(-0.10, 0.95, dot(NORMAL, LIGHT)) * min(SHADE, sun_and_shine.x) / PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0) * ATTENUATION / PI;
	}
}
