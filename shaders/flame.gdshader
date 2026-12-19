shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
// Jet d un réacteur : tube (y de 0 à -1) qui s évase vers le bas, cœur blanc bleuté, nœuds de choc, bords déchiquetés.

uniform float longueur = 60.0;
uniform float rayon = 3.6;
uniform float evase = 1.6;          // élargissement au bout
uniform float coeur = 0.0;          // 1 : cœur étroit et très brillant
uniform float force = 1.0;
uniform float remous = 1.0;         // bords agités par l air (0 dans le vide)
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
varying float k;

void vertex() {
	k = -VERTEX.y;
	float r = rayon * (mix(1.0, 0.72, smoothstep(0.0, 0.05, k)) + evase * pow(k, 0.85)) * mix(1.0, 0.5, coeur);
	float n = textureLod(bruit, vec2(UV.x * 2.0, k * longueur * 0.02 - TIME * 1.9), 0.0).r - 0.5;
	r *= 1.0 + n * 1.1 * remous * smoothstep(0.02, 0.5, k);
	VERTEX = vec3(VERTEX.x * r, -k * longueur, VERTEX.z * r);
	NORMAL = normalize(vec3(NORMAL.x, 0.0, NORMAL.z));
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float y = k * longueur;
	float n = texture(bruit, vec2(UV.x * 3.0, y * 0.018 - TIME * 2.6)).r * 0.6 + texture(bruit, vec2(UV.x * 7.0 + 0.3, y * 0.05 - TIME * 4.1)).r * 0.4;
	float bord = smoothstep(0.05, 1.0, face + (n - 0.5) * 0.9 * smoothstep(0.0, 0.3, k));
	float fin = 1.0 - smoothstep(0.35, 1.0, k + (n - 0.5) * 0.7);
	float choc = pow(0.5 + 0.5 * cos(y / rayon * 1.9), 6.0) * exp(-k * 7.0);            // nœuds de choc près de la tuyère
	float chaud = mix(exp(-k * 3.2), exp(-k * 1.4), coeur) * (0.65 + 0.7 * n);
	vec3 c = mix(vec3(0.02, 0.11, 1.0), vec3(0.07, 0.36, 1.0), smoothstep(0.15, 0.7, chaud));
	c = mix(c, vec3(0.75, 0.92, 1.0), smoothstep(0.62, 1.15, chaud * (0.5 + 0.5 * bord) + coeur * 0.22 + choc * 0.6));
	float a = bord * fin * mix(0.75, 0.95, coeur) * force;
	ALBEDO = c * a * (1.1 + 1.9 * chaud + 2.2 * choc + 0.7 * coeur);
	ALPHA = a * 0.75;
}
