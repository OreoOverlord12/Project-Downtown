shader_type spatial;
// A knocked out body as it disappears: more and more small dots are left out.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "people.gdshaderinc"
#include "shirt.gdshaderinc"
#include "camo.gdshaderinc"

uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 skin : source_color = vec4(0.80, 0.62, 0.50, 1.0);
uniform float gone = 0.0;
varying float kind;

void vertex() {
	paint = COLOR.rgb * COLOR.rgb;
	kind = COLOR.a;
	air_spot = light_spot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void fragment() {
	if (fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < gone) {
		discard;
	}
	vec4 s = texture(sheet, UV);
	vec3 c = real(s.rgb) * paint * (kind > 0.75 ? mix(vec3(1.0), real(team_color.rgb), s.a) : (kind > 0.25 ? real(skin.rgb) : vec3(1.0)));
	float glows = 0.0;
	if (camo_cover(kind, UV) > 0.5) {
		float detail = kind > 0.75 ? clamp(dot(paint, vec3(0.333)) * 1.25, 0.30, 1.0) : 0.72;
		c = real(s.rgb) * camo_color(camo_meters(UV), real(team_color.rgb), glows) * detail;
	}
	if (kind > 0.75 && number >= 0) {
		c = mix(c, vec3(0.90, 0.88, 0.83) * dot(paint, vec3(0.333)), number_at(UV));
	}
	if (!FRONT_FACING) {
		c *= 0.30;
	}
	float sun;
	vec3 light = air_at(NORMAL, INV_VIEW_MATRIX, sun);
	ALBEDO = shown(c);
	EMISSION = shown(c * light + c * glows * 0.55);
	sun_and_shine = vec2(sun, 0.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(-0.10, 0.95, dot(NORMAL, LIGHT)) * min(ATTENUATION, sun_and_shine.x) / PI;
	}
}
