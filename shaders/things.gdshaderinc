#include "people.gdshaderinc"
// Guns, doors, the RC car and other loose things.

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying flat vec3 info; // texture, shine, glow

vec3 thing_paint(vec3 tint, float team_part) {
	return tint * tint * mix(vec3(1.0), real(team_color.rgb), team_part);
}

void fragment() {
	vec3 c = real(texture(surfaces, vec3(UV, info.x)).rgb) * paint;
	float sun;
	vec3 light = air_at(NORMAL, INV_VIEW_MATRIX, sun);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = shown(c);
	EMISSION = shown(c * (light + info.z * 2.0) + light * (0.015 + info.y * (0.05 + 0.45 * edge)));
	if (heat > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.35, 0.0, 0.35);
		sun = 0.0;
	}
	sun_and_shine = vec2(sun, info.y);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * min(SHADE, sun_and_shine.x) / PI;
		DIFFUSE_LIGHT += sun;
		SPECULAR_LIGHT += sun * sun_and_shine.y * 1.4 * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 40.0);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0) * ATTENUATION / PI;
	}
}
