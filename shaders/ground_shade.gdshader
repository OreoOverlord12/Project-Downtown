shader_type spatial;
// The soft dark patch on the floor under people and other things that move. It keeps them
// from looking like they float, above all indoors and in the shade, where the sun doesn't
// draw a shadow.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

global uniform sampler3D air_light_up;
global uniform vec3 air_min;
global uniform vec3 air_size;
varying flat vec4 feet; // both feet, in meters from the middle
varying flat vec4 edge; // which way the floor ends (x, z), and how high each foot is
varying flat vec2 strength; // of the whole patch, of the part under the body
varying vec2 at;

void vertex() {
	feet = INSTANCE_CUSTOM;
	edge = COLOR;
	at = VERTEX.xz * max(length(MODEL_MATRIX[0].xyz), 1.9); // small things get the whole pattern, only smaller
	vec3 spot = clamp((MODEL_MATRIX[3].xyz + vec3(0.0, 0.6, 0.0) - air_min) / air_size, vec3(0.002), vec3(0.998));
	float sun = smoothstep(0.25, 0.75, textureLod(air_light_up, spot.xzy, 0.0).a);
	strength = vec2(length(MODEL_MATRIX[1].xyz), mix(0.90, 0.62, sun));
}

float foot(vec2 where, float up) {
	vec2 d = at - where;
	float wide = 0.022 * (1.0 + 5.0 * up);
	return 0.85 * (1.0 - 0.8 * up) * exp(-dot(d, d) / wide);
}

void fragment() {
	float size = dot(at, at);
	float open = 1.0 - strength.y * exp(-size / 0.20);
	open *= (1.0 - foot(feet.xy, edge.z)) * (1.0 - foot(feet.zw, edge.w));
	float dark = (1.0 - open) * strength.x * (1.0 - smoothstep(0.38, 0.85, size));
	dark *= 1.0 - smoothstep(0.02, 0.26, at.x * edge.x) * abs(edge.x);
	dark *= 1.0 - smoothstep(0.02, 0.26, at.y * edge.y) * abs(edge.y);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	dark = 1.0 - pow(1.0 - dark, 1.0 / 2.2); // this one mixes colors as they are on the screen
#endif
	ALBEDO = vec3(0.0);
	ALPHA = dark;
}
