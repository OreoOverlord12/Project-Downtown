shader_type spatial;
// Fire: one upright flame per place, always turned towards the camera. Used for the burning floor
// (many at once), for people who are on fire, and for the rag in Carl's bottle.
// Extra numbers per flame: a random start, how tall and how wide it is, and how far from the middle.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"
#include "held.gdshaderinc"

uniform bool held = false; // in your own hands
uniform bool many = true; // the numbers come with every single flame
uniform float power = 1.0;
uniform float grow = 1.0; // all of them taller and wider
uniform float start = 0.3; // makes single flames differ
uniform float age = 9.0; // seconds since the fire started: it spreads from the middle...
uniform float left = 9.0; // ...and until it's out
varying vec4 extra;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	extra = many ? INSTANCE_CUSTOM : vec4(start, 1.0, 1.0, 0.0);
	extra.w = smoothstep(0.0, 0.35, age - extra.w * 0.07) * smoothstep(0.0, 0.5, left);
	extra.y *= 0.25 + 0.75 * extra.w;
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz) * extra.z, length(MODEL_MATRIX[1].xyz) * extra.y, 1.0) * grow;
	// The square stands on its lower edge and turns around the upright axis only.
	vec3 toward = normalize(vec3(INV_VIEW_MATRIX[3].x - MODEL_MATRIX[3].x, 0.0001, INV_VIEW_MATRIX[3].z - MODEL_MATRIX[3].z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), toward));
	if (held) {
		VERTEX.y += 0.5;
		PROJECTION_MATRIX = held_lens(PROJECTION_MATRIX);
		Z_CLIP_SCALE = 0.2;
	} else {
		vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x * size.x + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * size.y;
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		MODELVIEW_MATRIX = mat4(1.0);
	}
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); // up from 0 to 1
	float t = TIME * 1.35 + extra.x * 37.0;
	float n = noise(vec2(p.x * 2.2 + extra.x * 19.0, p.y * 2.4 - t * 2.0)) * 0.60 + noise(vec2(p.x * 5.2 - extra.x * 7.0, p.y * 4.6 - t * 3.6)) * 0.40;
	p.x += (n - 0.5) * 1.25 * p.y + sin(t * 2.3 + p.y * 3.0) * 0.12 * p.y;
	// Round at the bottom, then licking upwards into thin tongues.
	float wide = mix(0.42, 0.92, smoothstep(0.0, 0.20, p.y)) * (1.0 - smoothstep(0.10, 1.05, p.y)) * (0.70 + 0.55 * n);
	float body = smoothstep(1.0, 0.15, abs(p.x) / max(wide, 0.02));
	float hot = clamp(body * (1.15 - p.y * 0.95) * (0.42 + 1.15 * n) - 0.08, 0.0, 1.0) * smoothstep(0.0, 0.05, p.y) * smoothstep(1.0, 0.75, p.y);
	vec3 c = mix(vec3(0.62, 0.05, 0.0), vec3(1.0, 0.30, 0.02), smoothstep(0.05, 0.40, hot));
	c = mix(c, vec3(1.0, 0.72, 0.22), smoothstep(0.45, 1.0, hot));
	ALBEDO = shown(c * (0.9 + 0.8 * hot) * power);
	ALPHA = smoothstep(0.02, 0.42, hot) * 0.88 * smoothstep(0.0, 0.3, extra.w);
}
