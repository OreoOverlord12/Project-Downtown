// The number on the shirt: painted right onto the front and back of the paint sheet.
uniform int number = -1;
uniform vec3 number_front = vec3(0.0, 1.25, 0.2); // sideways, height, size in meters
uniform vec3 number_back = vec3(0.0, 1.28, 0.24);
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;

// How much of a digit is at this spot of the sheet. The front of the body is in its first
// quarter, the back in the second; both are 512 dots per meter.
float number_at(vec2 uv) {
	bool behind = uv.x > 0.25;
	vec3 spot = behind ? number_back : number_front;
	vec2 middle = vec2(behind ? 0.375 + 0.25 * spot.x : 0.125 - 0.25 * spot.x, 1.0 - spot.y * 0.5);
	vec2 d = (uv - middle) * vec2(4.0, 2.0) / vec2(spot.z * 0.5, spot.z);
	bool two = number > 9;
	vec2 cell = vec2(d.x + (two ? 1.0 : 0.5), d.y + 0.5);
	// How many dots of the digits land on one pixel here (each digit is 128 by 256 dots).
	vec2 step_x = dFdx(d) * vec2(128.0, 256.0);
	vec2 step_y = dFdy(d) * vec2(128.0, 256.0);
	float blur = 0.25 * log2(max(dot(step_x, step_x) * dot(step_y, step_y), 1.0));
	if (number < 0 || uv.x > 0.5 || cell.y < 0.0 || cell.y > 1.0 || cell.x < 0.0 || cell.x > (two ? 2.0 : 1.0)) {
		return 0.0;
	}
	int digit = two ? (cell.x < 1.0 ? number / 10 : number % 10) : number;
	float x = fract(min(cell.x, 1.999));
	// Far away, a neighbor in the picture of all digits must not leak in at the edges.
	float own = smoothstep(0.0, 0.05, x) * smoothstep(0.0, 0.05, 1.0 - x);
	return textureLod(digits, vec2((float(digit) + x) * 0.1, cell.y), min(blur, 4.0)).r * own;
}
