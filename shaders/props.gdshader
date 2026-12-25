shader_type spatial;
// Furniture, cars, lamps and everything else that isn't a big flat surface. Its light was
// worked out in advance for every corner.
render_mode ambient_light_disabled, specular_disabled;
#include "common.gdshaderinc"

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying flat vec3 info; // texture, shine, glow
varying vec3 tint;
varying vec4 baked;
varying vec2 sun_and_shine;

void vertex() {
	info = vec3(floor(CUSTOM0.r * 255.0 + 0.5), CUSTOM0.g, CUSTOM0.b);
	tint = COLOR.rgb * COLOR.rgb;
	baked = vec4(unpack_light(CUSTOM1.rgb), CUSTOM1.a);
}

void fragment() {
	vec3 paint = real(texture(surfaces, vec3(UV, info.x)).rgb) * tint;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = shown(paint);
	EMISSION = shown(paint * (baked.rgb + info.z * 2.0) + baked.rgb * info.y * (0.05 + 0.55 * edge));
	sun_and_shine = vec2(baked.a, info.y);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * min(ATTENUATION, sun_and_shine.x) / PI;
		DIFFUSE_LIGHT += sun;
		SPECULAR_LIGHT += sun * sun_and_shine.y * 1.6 * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 48.0);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0) * ATTENUATION / PI;
	}
}
