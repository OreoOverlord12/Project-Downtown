shader_type spatial;
// Bullet holes and scorch marks on walls and floors.
render_mode unshaded, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"

global uniform sampler3D air_light_up;
global uniform sampler3D air_light_down;
global uniform vec3 air_min;
global uniform vec3 air_size;
uniform sampler2D marks : source_color, filter_linear_mipmap;
varying vec3 light_here;
varying float strength;

void vertex() {
	float n = floor(INSTANCE_CUSTOM.x * 8.0 + 0.01);
	strength = INSTANCE_CUSTOM.y;
	UV = (UV + vec2(mod(n, 4.0), floor(n / 4.0))) * vec2(0.25, 0.5);
	vec3 nrm = normalize(MODEL_MATRIX[2].xyz);
	vec3 at = clamp((MODEL_MATRIX[3].xyz + nrm * 0.25 - air_min) / air_size, vec3(0.002), vec3(0.998));
	vec4 up = textureLod(air_light_up, at.xzy, 0.0);
	light_here = unpack_light(mix(textureLod(air_light_down, at.xzy, 0.0).rgb, up.rgb, nrm.y * 0.5 + 0.5)) + vec3(1.0, 0.93, 0.80) * 0.6 * smoothstep(0.25, 0.75, up.a);
}

void fragment() {
	vec4 m = texture(marks, UV);
	ALBEDO = shown(real(m.rgb) * light_here);
	ALPHA = m.a * strength;
}
