shader_type spatial;
// The gun in your own hands.
render_mode ambient_light_disabled, specular_disabled;
#define HELD
#include "things.gdshaderinc"
#include "held.gdshaderinc"

void vertex() {
	info = vec3(floor(CUSTOM0.r * 255.0 + 0.5), CUSTOM0.g, CUSTOM0.b);
	paint = thing_paint(COLOR.rgb, CUSTOM0.a);
	skin_spot = VERTEX;
	skin_base = vec2(CUSTOM0.a, dot(COLOR.rgb * COLOR.rgb, vec3(0.333)));
	air_spot = light_spot(CAMERA_POSITION_WORLD, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	PROJECTION_MATRIX = held_lens(PROJECTION_MATRIX);
	Z_CLIP_SCALE = 0.2;
}
