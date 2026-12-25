// Your own hands and gun are drawn with their own lens, and squeezed close to the eye so
// they never poke into walls. They are lit by where you stand.
uniform float lens = 58.0; // how wide that lens is, in degrees, top to bottom

mat4 held_lens(mat4 p) {
	float aspect = p[1][1] / p[0][0];
	float zoom = sign(p[1][1]) / tan(radians(lens) * 0.5);
	p[0][0] = zoom / aspect;
	p[1][1] = zoom;
	return p;
}
