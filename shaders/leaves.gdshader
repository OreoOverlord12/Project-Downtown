shader_type spatial;
// Trees and bushes: little cards of leaves that sway a bit.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "common.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 tint;
varying vec4 baked;

void vertex() {
	tint = COLOR.rgb * COLOR.rgb;
	baked = vec4(unpack_light(CUSTOM1.rgb), CUSTOM1.a);
	float sway = CUSTOM0.a;
	VERTEX += vec3(sin(TIME * 1.3 + VERTEX.x * 1.7), 0.5 * sin(TIME * 1.9 + VERTEX.z * 2.1), cos(TIME * 1.1 + VERTEX.z * 1.9)) * 0.045 * sway;
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 c = real(leaf.rgb) * tint;
	ALBEDO = shown(c);
	EMISSION = shown(c * baked.rgb);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Leaves let light through, so both sides glow.
		DIFFUSE_LIGHT += LIGHT_COLOR * (0.30 + 0.45 * abs(dot(NORMAL, LIGHT))) * baked.a / PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.5 * ATTENUATION / PI;
	}
}
