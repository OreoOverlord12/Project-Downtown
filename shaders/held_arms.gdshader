shader_type spatial;
// Your own arms.
render_mode ambient_light_disabled, specular_disabled;
#define HELD
#include "person.gdshaderinc"
#include "held.gdshaderinc"

void vertex() {
	paint = COLOR.rgb * COLOR.rgb;
	kind = COLOR.a;
	head = 0.0;
	air_spot = light_spot(CAMERA_POSITION_WORLD, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	PROJECTION_MATRIX = held_lens(PROJECTION_MATRIX);
	Z_CLIP_SCALE = 0.2;
}
