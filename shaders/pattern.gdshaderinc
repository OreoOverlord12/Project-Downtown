// Noise for the camos and weapon skins.

float pt_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.37, 0.71));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float pt_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(pt_hash(i), pt_hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(pt_hash(i + vec3(0.0, 1.0, 0.0)), pt_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(pt_hash(i + vec3(0.0, 0.0, 1.0)), pt_hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(pt_hash(i + vec3(0.0, 1.0, 1.0)), pt_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// Two layers: big blotches with ragged edges.
float pt_blotch(vec3 p) {
	return pt_noise(p) * 0.68 + pt_noise(p * 2.7 + 5.3) * 0.32;
}
