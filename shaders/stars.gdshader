shader_type sky;
// ciel de l'espace : étoiles de plusieurs éclats et couleurs, Voie lactée, soleil éblouissant

uniform vec3 soleil = vec3(0.84, 0.41, 0.36);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 col = vec3(0.0);
	vec3 axe = normalize(vec3(0.35, 0.62, 0.70));
	float b = dot(EYEDIR, axe);
	float bande = exp(-b * b * 22.0);
	vec2 q = vec2(atan(EYEDIR.x, EYEDIR.z) / TAU, b * 0.5);
	float n = textureLod(bruit, q * vec2(3.0, 1.3), 0.0).r * 0.6 + textureLod(bruit, q * vec2(9.0, 4.0) + 0.3, 0.0).r * 0.4;
	float voie = bande * smoothstep(0.3, 0.75, n);
	voie *= 1.0 - 0.85 * smoothstep(0.5, 0.62, textureLod(bruit, q * vec2(5.0, 3.0) + 0.6, 0.0).r) * exp(-b * b * 120.0);   // nuages sombres
	col += mix(vec3(0.10, 0.13, 0.22), vec3(0.30, 0.24, 0.20), smoothstep(0.45, 0.8, n)) * voie * 1.3;
	for (int k = 0; k < 3; k++) {
		float sc = k == 0 ? 150.0 : (k == 1 ? 320.0 : 620.0);
		vec3 c = floor(EYEDIR * sc);
		float h = hash(c + float(k) * 13.0);
		float seuil = k == 0 ? 0.9985 : 0.9955 - 0.008 * bande;
		if (h > seuil) {
			vec3 ctr = (c + 0.5) / sc;
			float d = length(EYEDIR - normalize(ctr)) * sc;
			float t = hash(c + 3.0);
			vec3 teinte = t < 0.2 ? vec3(1.0, 0.72, 0.5) : (t > 0.75 ? vec3(0.65, 0.8, 1.0) : vec3(1.0, 0.97, 0.92));
			col += teinte * smoothstep(0.5, 0.0, d) * (h - seuil) / (1.0 - seuil) * (k == 0 ? 2.2 : 0.9);
		}
	}
	float s = dot(EYEDIR, normalize(soleil));
	col += vec3(1.0, 0.97, 0.9) * (smoothstep(0.99965, 0.9998, s) * 60.0 + pow(max(s, 0.0), 900.0) * 1.6 + pow(max(s, 0.0), 60.0) * 0.12);
	COLOR = col;
}
