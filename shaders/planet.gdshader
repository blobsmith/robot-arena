shader_type spatial;
render_mode unshaded;
// Mars vue de l'espace : relief en bruit, régions sombres, calottes polaires, éclairage d'un côté

uniform vec3 light_dir = vec3(0.85, 0.3, -0.45);
uniform float grey = 0.0;   // 1 = Lune : gris, sans calottes
varying vec3 n_obj;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	n_obj = normalize(VERTEX);
}

void fragment() {
	vec3 n = normalize(n_obj);
	float f = fbm(n * 3.0);
	float g = fbm(n * 7.0 + 5.0);
	float d = fbm(n * 28.0 + 11.0);
	vec3 col = mix(vec3(0.45, 0.18, 0.08), vec3(0.80, 0.45, 0.24), f);
	col = mix(col, vec3(0.22, 0.09, 0.05), smoothstep(0.52, 0.68, g) * 0.7);   // grandes régions sombres
	col *= 0.85 + 0.3 * d;                                                     // détail
	float cap = smoothstep(0.84, 0.88, abs(n.y) + (f - 0.5) * 0.12);
	col = mix(col, vec3(0.93, 0.9, 0.88), cap * (1.0 - grey));
	col = mix(col, vec3(dot(col, vec3(0.45, 0.4, 0.15)) * 1.3), grey);                                // calottes polaires
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float l = max(dot(wn, normalize(light_dir)), 0.0);
	ALBEDO = col * (0.03 + 0.97 * l);
}
