#include "people.gdshaderinc"
// Guns, doors, the RC car and other loose things.

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int skin = 0; // weapons only, see Cosmetics: 1 woodland, 2 walnut, 3 neon circuit, 4 gold
uniform vec2 team_keep = vec2(-100.0, 100.0); // team-colored parts stay that way under a skin, between these two places along the gun
varying flat vec3 info; // texture, shine, glow
varying vec3 skin_spot; // where on the thing, in meters
varying vec2 skin_base; // team part and how light the surface is without a skin

#include "skins.gdshaderinc"

vec3 thing_paint(vec3 tint, float team_part) {
	return tint * tint * mix(vec3(1.0), real(team_color.rgb), team_part);
}

void fragment() {
	vec3 c = real(texture(surfaces, vec3(UV, info.x)).rgb) * paint;
	float shine = info.y;
	float glows = info.z * 2.0;
	vec3 lit_up = vec3(0.0);
	// The team color stays, and so do lenses, glowing dots and the dark insides of barrels.
	bool team_here = skin_base.x >= 0.5 && skin_spot.z > team_keep.x && skin_spot.z < team_keep.y;
	if (skin > 0 && !team_here && info.z < 0.01 && skin_base.y > 0.004) {
		c = skin_color(c, skin_spot, skin_base.y, shine, lit_up);
	}
	float sun;
	vec3 light = air_at(NORMAL, INV_VIEW_MATRIX, sun);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = shown(c);
	EMISSION = shown(c * (light + glows) + light * (0.015 + shine * (0.05 + 0.45 * edge)) * mix(vec3(1.0), c * 2.2, skin == 4 ? 0.8 : 0.0) + lit_up);
	if (heat > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.35, 0.0, 0.35);
		sun = 0.0;
	}
	sun_and_shine = vec2(sun, shine);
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
