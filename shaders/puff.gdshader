shader_type spatial;
// Smoke, dust and fire. Each puff always faces the camera.
// Extra numbers per puff: picture (0..3), turn, heat (1 = fire), how much has dissolved.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
#include "common.gdshaderinc"

global uniform sampler3D air_light_up;
global uniform sampler3D air_light_down;
global uniform vec3 air_min;
global uniform vec3 air_size;
uniform sampler2D puffs : filter_linear_mipmap;
varying vec3 light_here;
varying vec4 extra;
varying vec4 tint;

void vertex() {
	extra = INSTANCE_CUSTOM;
	tint = COLOR;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = clamp((MODEL_MATRIX[3].xyz - air_min) / air_size, vec3(0.002), vec3(0.998));
	vec4 up = textureLod(air_light_up, at.xzy, 0.0);
	light_here = unpack_light(mix(textureLod(air_light_down, at.xzy, 0.0).rgb, up.rgb, 0.65)) + vec3(1.0, 0.93, 0.80) * 0.75 * smoothstep(0.25, 0.75, up.a);
	float a = extra.y * TAU;
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	float n = floor(extra.x * 4.0);
	UV = (UV + vec2(mod(n, 2.0), floor(n * 0.5))) * 0.5;
}

void fragment() {
	vec3 p = texture(puffs, UV).rgb; // how thick, how lit, noise
	float gone = extra.w;
	float thick = clamp((p.r - gone * (0.35 + 0.65 * p.b)) / max(1.0 - gone * 0.6, 0.2), 0.0, 1.0);
	float heat = extra.z * smoothstep(0.05, 0.75, p.r + (p.b - 0.5) * 0.5);
	vec3 fire = mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.62, 0.14), smoothstep(0.15, 0.55, heat));
	fire = mix(fire, vec3(1.0, 0.95, 0.70), smoothstep(0.55, 1.0, heat)) * (0.6 + 1.9 * heat);
	vec3 smoke = tint.rgb * light_here * (0.45 + 0.85 * p.g);
	ALBEDO = shown(mix(smoke, fire, clamp(heat * 1.6, 0.0, 1.0)));
	ALPHA = thick * tint.a;
}
