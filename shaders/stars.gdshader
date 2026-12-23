shader_type sky;
// ciel de l'espace : étoiles de plusieurs éclats et couleurs, Voie lactée, soleil éblouissant

uniform vec3 soleil = vec3(0.84, 0.41, 0.36);
uniform float rayon = 0.018;              // taille du Soleil : 2 degrés de large (le vrai, vu de la Lune : 0,5)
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
	voie *= 1.0 - 0.6 * smoothstep(0.42, 0.72, textureLod(bruit, q * vec2(5.0, 3.0) + 0.6, 0.0).r) * exp(-b * b * 120.0);   // nuages sombres
	col += mix(vec3(0.10, 0.13, 0.22), vec3(0.30, 0.24, 0.20), smoothstep(0.45, 0.8, n)) * voie * 0.42;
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
	// le Soleil : disque granuleux, bord plus sombre, couronne en longs filets et halo
	vec3 S = normalize(soleil);
	float s = dot(EYEDIR, S);
	if (s > 0.5) {
		vec3 X = normalize(cross(vec3(0.0, 1.0, 0.0), S));
		vec3 Y = cross(S, X);
		vec2 p = vec2(dot(EYEDIR, X), dot(EYEDIR, Y)) / rayon;
		float r = length(p);
		float a = atan(p.y, p.x) / TAU;
		float g = textureLod(bruit, p * 0.55, 0.0).r * 0.6 + textureLod(bruit, p * 1.7 + 0.4, 0.0).r * 0.4;
		float bord = sqrt(max(1.0 - r * r, 0.0));
		col = mix(col, mix(vec3(1.0, 0.62, 0.28), vec3(1.0, 0.95, 0.84), smoothstep(0.0, 0.55, bord)) * (7.0 + 15.0 * bord) * (0.62 + 0.76 * g), smoothstep(1.01, 0.985, r));
		float dehors = max(r - 1.0, 0.0);
		float filet = textureLod(bruit, vec2(a * 3.0, 0.11 + dehors * 0.015), 0.0).r * 0.55 + textureLod(bruit, vec2(a * 9.0, 0.53 + dehors * 0.03), 0.0).r * 0.45;
		float cour = exp(-dehors * 3.2) * 3.0 + exp(-dehors * mix(3.0, 0.75, smoothstep(0.35, 0.8, filet))) * 0.6;
		float loin = smoothstep(0.5, 0.85, s);
		col += vec3(1.0, 0.90, 0.76) * cour * smoothstep(0.98, 1.02, r) * loin;
		col += vec3(1.0, 0.93, 0.84) * (0.22 * exp(-r * 0.32) + 0.03 * exp(-r * 0.075)) * loin;
	}
	COLOR = col;
}
