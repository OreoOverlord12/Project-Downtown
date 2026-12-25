shader_type spatial;
// Glowing lines: tracers and sparks. Each one is a flat strip that turns to the camera.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

varying vec4 tint;

void vertex() {
	tint = COLOR;
	vec3 along = MODEL_MATRIX[2].xyz; // full length
	float width = length(MODEL_MATRIX[0].xyz);
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 at = middle + along * VERTEX.y;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	vec3 side = normalize(cross(along, to_eye));
	// Never thinner than about a pixel, or far tracers would flicker.
	float far = length(CAMERA_POSITION_WORLD - at);
	at += side * VERTEX.x * max(width, far * 0.0011);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = at;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.35, UV.y);
	ALBEDO = tint.rgb * tint.a * (across * across * 0.7 + pow(across, 6.0) * 1.6) * along;
}
