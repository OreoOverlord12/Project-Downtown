shader_type spatial;
// A parked car, the truck or the bus once it has been taken out of the city's meshes to burn: looks like
// props.gdshader, and chars more and more. Torn metal is seen from both sides.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "common.gdshaderinc"

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scorch = 0.0; // 0: like new, 1: a burnt-out wreck
uniform float heat = 0.0; // how much it glows here and there while it burns
uniform float glass = 0.0; // the windows: 0 whole, 1 cracked, 2 burnt out
uniform float least = 0.0; // if above 0: this charred, whatever "scorch" says
varying flat float window; // 1 for the windows
varying flat vec3 info; // texture, shine, glow
varying vec3 tint;
varying vec4 baked;
varying vec2 sun_and_shine;
varying vec3 spot;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	info = vec3(floor(CUSTOM0.r * 255.0 + 0.5), CUSTOM0.g, CUSTOM0.b);
	tint = COLOR.rgb * COLOR.rgb;
	baked = vec4(unpack_light(CUSTOM1.rgb), CUSTOM1.a);
	spot = VERTEX;
	window = info.y > 0.98 && info.z < 0.01 && dot(tint, vec3(1.0)) < 0.05 ? 1.0 : 0.0;
}

void fragment() {
	vec3 paint = real(texture(surfaces, vec3(UV, info.x)).rgb) * tint;
	// Patches char first and grow together; the upper parts go first.
	float n = noise(spot * 2.1) * 0.65 + noise(spot * 6.7) * 0.35;
	float charred = least > 0.0 ? least : scorch;
	float reach = charred * 1.45 - 0.2 + max(spot.y - 0.7, 0.0) * 0.18 * charred;
	float burnt = charred > 0.0 ? smoothstep(n - 0.14, n + 0.14, reach) : 0.0;
	vec3 ash = vec3(0.016, 0.013, 0.012) + vec3(0.040, 0.016, 0.006) * smoothstep(0.55, 0.90, noise(spot * 1.7 + 9.0)) + vec3(0.010) * noise(spot * 9.0);
	paint = mix(paint, ash, burnt);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float shine = info.y * (1.0 - burnt);
	// The windows stay as solid as they were, since they still stop bullets: cracked at first, then black with soot.
	if (window > 0.5 && glass > 0.5) {
		float crack = max(1.0 - smoothstep(0.008, 0.022, abs(noise(spot * 5.5) - 0.5)), 1.0 - smoothstep(0.006, 0.018, abs(noise(spot * 11.0 + 5.0) - 0.5)));
		if (glass < 1.5) {
			paint = mix(paint, vec3(0.42, 0.45, 0.47), crack * 0.85);
		} else {
			paint = vec3(0.003) + vec3(0.09, 0.095, 0.1) * crack * smoothstep(0.35, 0.7, noise(spot * 2.3 + 3.0));
			shine = 0.0;
		}
	}
	// Glowing seams, fine and broken up, more in some places than in others.
	float ember = heat * smoothstep(0.76, 0.95, noise(spot * vec3(11.0, 5.0, 11.0) + vec3(0.0, -TIME * 0.9, TIME * 0.3))) * smoothstep(0.45, 0.8, noise(spot * 1.4 + 31.0)) * burnt;
	if (!FRONT_FACING) {
		paint *= 0.35;
		shine = 0.0;
	}
	ALBEDO = shown(paint);
	EMISSION = shown(paint * (baked.rgb + info.z * 2.0 * (1.0 - burnt)) + baked.rgb * shine * (0.05 + 0.55 * edge) + vec3(1.0, 0.2, 0.02) * ember * 0.8);
	sun_and_shine = vec2(baked.a, shine);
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
