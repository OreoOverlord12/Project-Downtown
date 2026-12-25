shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "things.gdshaderinc"

void vertex() {
	info = vec3(floor(CUSTOM0.r * 255.0 + 0.5), CUSTOM0.g, CUSTOM0.b);
	paint = thing_paint(COLOR.rgb, CUSTOM0.a);
	air_spot = light_spot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
}
