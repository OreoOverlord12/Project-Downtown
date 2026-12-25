// Shared by everything that uses the city's pre-worked light.
// Light is stored as sqrt(value / 4), which keeps dark places smooth.

vec3 unpack_light(vec3 c) {
	return c * c * 4.0;
}

// The OpenGL fallback (for PCs without Vulkan) hands over colors as they are on the screen
// and wants them back that way. The other renderers work with real brightness.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 real(vec3 c) {
	return pow(c, vec3(2.2));
}
vec3 shown(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}
#else
vec3 real(vec3 c) {
	return c;
}
vec3 shown(vec3 c) {
	return c;
}
#endif
