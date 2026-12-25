shader_type spatial;
// Splinters, chips and empty shells flying around.
render_mode ambient_light_disabled, specular_disabled;
#include "people.gdshaderinc"

void vertex() {
	paint = COLOR.rgb * COLOR.rgb;
	air_spot = MODEL_MATRIX[3].xyz + vec3(0.0, 0.15, 0.0);
}

void fragment() {
	float sun;
	vec3 light = air_at(NORMAL, INV_VIEW_MATRIX, sun);
	ALBEDO = shown(paint);
	EMISSION = shown(paint * light);
	sun_and_shine = vec2(sun, 0.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * min(ATTENUATION, sun_and_shine.x) / PI;
	}
}
