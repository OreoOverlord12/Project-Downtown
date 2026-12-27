shader_type spatial;
// Walls, floors and streets. Sky light, lamps and bounced light come from the light map.
// Only the sun itself is worked out live, so that people can cast shadows.
render_mode ambient_light_disabled, specular_disabled;
#include "common.gdshaderinc"

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_map : filter_linear, repeat_disable;
// The same without the things that can break, and without the light of the lamps among them. And where
// they are gone: red for things, green for lamps. See PropViews.
uniform sampler2D bare_map : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D dark_map : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D gone_map : filter_linear, repeat_disable, hint_default_black;
varying flat vec3 info; // texture, shine, glow
varying vec3 tint;
varying vec2 sun_and_shine;

void vertex() {
	info = vec3(floor(CUSTOM0.r * 255.0 + 0.5), CUSTOM0.g, CUSTOM0.b);
	tint = COLOR.rgb * COLOR.rgb;
}

void fragment() {
	vec4 baked = texture(light_map, UV2);
	vec2 gone = textureLod(gone_map, UV2, 0.0).rg;
	if (gone.r > 0.004) {
		baked = mix(baked, textureLod(bare_map, UV2, 0.0), gone.r);
	}
	if (gone.g > 0.004) {
		// Where something still stands in the way of the lamp, it was dark already.
		baked.rgb = mix(baked.rgb, min(baked.rgb, textureLod(dark_map, UV2, 0.0).rgb), gone.g);
	}
	vec3 light = unpack_light(baked.rgb);
	vec3 paint = real(texture(surfaces, vec3(UV, info.x)).rgb) * tint;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = shown(paint);
	EMISSION = shown(paint * (light + info.z * 2.0) + light * info.y * (0.03 + 0.55 * edge));
	sun_and_shine = vec2(baked.a, info.y);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * min(ATTENUATION, sun_and_shine.x) / PI;
		DIFFUSE_LIGHT += sun;
		SPECULAR_LIGHT += sun * sun_and_shine.y * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 60.0);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0) * ATTENUATION / PI;
	}
}
