shader_type sky;
// ciel de l'espace : noir avec des étoiles

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 col = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float sc = k == 0 ? 220.0 : 480.0;
		vec3 c = floor(EYEDIR * sc);
		float h = hash(c + float(k) * 13.0);
		if (h > 0.996) {
			vec3 ctr = (c + 0.5) / sc;
			float d = length(EYEDIR - normalize(ctr)) * sc;
			float b = smoothstep(0.5, 0.0, d) * (h - 0.996) * 250.0;
			col += vec3(0.85 + 0.15 * hash(c + 3.0), 0.9, 1.0) * b;
		}
	}
	COLOR = col;
}
