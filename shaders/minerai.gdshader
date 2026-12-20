shader_type spatial;
// Minerai très fin, presque noir : chaque grain est une petite facette inclinée au hasard, calculée ici (pas de géométrie).
// Le ciel lunaire est noir, il n y a rien à refléter : on imagine deux lueurs violettes que les grains attrapent selon
// l angle de vue. Au loin, les grains plus petits qu un pixel se fondent en un reflet doux (pas de scintillement).
uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// grain le plus proche : xyz = hasard du grain, w = distance au joint (0 = entre deux grains)
vec4 grains(vec2 p) {
	vec2 c = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	vec3 h = vec3(0.0);
	for (int y = -1; y <= 1; y++)
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec3 k = hasard(c + o);
			vec2 e = o + k.xy - f;
			float d = dot(e, e);
			if (d < d1) { d2 = d1; d1 = d; h = k; } else if (d < d2) d2 = d;
		}
	return vec4(h, sqrt(d2) - sqrt(d1));
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 a = abs(n);
	vec2 p = a.y > a.x && a.y > a.z ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float gros = texture(relief, p * 0.35).r;
	float moyen = texture(relief, p * 1.3 + 0.4).r;
	float sable = smoothstep(0.35, 0.65, moyen);
	float px = max(length(fwidth(p)), 0.0001);
	float kf = 1.0 - smoothstep(0.25, 0.8, px * 75.0);      // grains de 1 cm, visibles de près
	float km = 1.0 - smoothstep(0.25, 0.8, px * 30.0);      // graviers de 3 cm
	vec4 gf = kf > 0.0 ? grains(p * 75.0) : vec4(0.5);
	vec4 gm = km > 0.0 ? grains(p * 30.0 + 7.0) : vec4(0.5);
	vec3 nf = normalize(n + (gf.xyz - 0.5) * 1.1 * kf + (gm.xyz - 0.5) * 0.7 * km);
	float creux = mix(1.0, smoothstep(0.0, 0.18, gf.w), kf) * mix(1.0, smoothstep(0.0, 0.15, gm.w), km);

	vec3 r = reflect(-v, nf);
	float l1 = pow(max(dot(r, normalize(vec3(0.55, 0.55, 0.45))), 0.0), mix(5.0, 18.0, kf));
	float l2 = pow(max(dot(r, normalize(vec3(-0.65, 0.35, -0.6))), 0.0), mix(4.0, 14.0, kf));
	vec3 violet = mix(vec3(0.30, 0.07, 0.95), vec3(0.72, 0.16, 0.95), gf.z);
	float rare = mix(0.08 + 0.75 * sable * sable, step(0.80, gf.x) * 2.6 + 0.10, kf);        // un grain sur cinq lance un éclat
	ALBEDO = vec3(0.0075, 0.006, 0.011) * (0.4 + gros) * mix(0.35, 1.0, creux);
	METALLIC = 0.0;
	SPECULAR = 0.28 * mix(0.3, 1.0, creux);
	ROUGHNESS = mix(0.80 - 0.22 * sable, 0.26, kf);       // au loin : mat et grenu, pas mouillé
	EMISSION = (violet * l1 + vec3(0.20, 0.12, 0.85) * l2 * 0.35) * rare * creux * 0.65;
	NORMAL = normalize((VIEW_MATRIX * vec4(nf, 0.0)).xyz);
}
