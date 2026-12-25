shader_type spatial;
// The players, as others see them. The inside of sleeves and collars shows too.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "person.gdshaderinc"

void vertex() {
	paint = COLOR.rgb * COLOR.rgb;
	kind = COLOR.a;
	head = UV2.x;
	air_spot = light_spot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
}
