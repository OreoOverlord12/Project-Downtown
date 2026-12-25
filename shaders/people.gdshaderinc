#include "common.gdshaderinc"
// For everything that moves: people, guns, doors, the RC car. It asks the "light in the
// air" around it, which was worked out together with the city, so someone standing inside
// a room looks like it.

// Your own hands and gun don't take part in the live shadows, or your own body (which you
// can't see, but which does cast a shadow) would darken them.
#ifdef HELD
#define SHADE 1.0
#else
#define SHADE ATTENUATION
#endif

global uniform sampler3D air_light_up;
global uniform sampler3D air_light_down;
global uniform vec3 air_min;
global uniform vec3 air_size;

uniform vec4 team_color : source_color = vec4(1.0);
uniform float heat = 0.0; // 1 while seen through the infrared scope
// With an infrared red dot sight only what is behind its glass looks hot. Zeros: everything.
uniform vec2 lens_at = vec2(0.0);
uniform vec4 lens_turn = vec4(0.0);

bool looks_hot(vec2 screen_spot) {
	vec2 p = screen_spot - lens_at;
	vec2 q = abs(vec2(dot(lens_turn.xy, p), dot(lens_turn.zw, p)));
	return heat > 0.5 && max(q.x, q.y) < 1.0;
}
uniform float shield = 0.0; // 1 right after spawning
varying vec3 air_spot;
varying vec3 paint;
varying vec2 sun_and_shine;

vec3 light_spot(vec3 world_pos, vec3 world_normal) {
	return world_pos + world_normal * 0.22;
}

vec3 air_at(vec3 view_normal, mat4 inv_view, out float sun) {
	vec3 at = clamp((air_spot - air_min) / air_size, vec3(0.002), vec3(0.998));
	vec4 up = texture(air_light_up, at.xzy);
	vec4 down = texture(air_light_down, at.xzy);
	vec3 n = normalize((inv_view * vec4(view_normal, 0.0)).xyz);
	sun = smoothstep(0.25, 0.75, up.a);
	return unpack_light(mix(down.rgb, up.rgb, n.y * 0.5 + 0.5));
}
