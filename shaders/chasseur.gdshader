shader_type spatial;
// Peinture des chasseurs : tôles découpées, joints, rivets, trappes, bandes de couleur, éclats sur les arêtes, coulures vers l arrière.
// UV en mètres ; couleur de sommet rouge = arête (voir ChasseurModele).

uniform vec3 teinte : source_color = vec3(0.7);
uniform vec3 teinte2 : source_color = vec3(0.5, 0.1, 0.07);
uniform int schema = 0;                  // 1 : bandes rouges de notre chasseur, 2 : filets lumineux des ennemis
uniform float metal = 0.2;
uniform float rugosite = 0.5;
uniform float usure = 0.5;
uniform vec2 taille = vec2(2.4, 1.5);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float touche = 0.0;     // éclair quand le chasseur est touché
varying float arete;
varying vec3 lp;

void vertex() {
	arete = COLOR.r;
	lp = VERTEX;
}

float hash(vec2 p) { return fract(sin(dot(mod(p, 977.0), vec2(127.1, 311.7))) * 43758.5453); }
float bande(float v, float a, float b, float e) { return smoothstep(a - e, a + e, v) * (1.0 - smoothstep(b - e, b + e, v)); }

void fragment() {
	vec2 p = UV;
	float px = max(length(fwidth(p)) * 0.7, 0.0005);
	float gros = texture(bruit, p * 0.09 + lp.xz * 0.013).r;
	float moyen = texture(bruit, p * 0.31 + 0.31).r;
	float fin = texture(bruit, p * 1.7 + 0.17).r;
	vec3 gb = texture(grain, p / 1.6).rgb;

	// découpe des tôles
	vec2 t = taille;
	vec2 id = floor(p / t);
	vec2 q = fract(p / t) * t;
	vec2 cle = id;
	for (int k = 0; k < 3; k++) {
		if (hash(cle + float(k) * 7.3) < 0.22 + 0.14 * float(k)) break;
		float ou = 0.35 + 0.3 * step(0.5, hash(cle + 3.1));
		if (t.x * (0.6 + 0.8 * hash(cle + 1.9)) > t.y) {
			float c = t.x * ou; float s = step(c, q.x);
			q.x -= c * s; t.x = mix(c, t.x - c, s); cle = cle * 1.7 + vec2(s * 3.0 + 1.0, 0.37 * float(k));
		} else {
			float c = t.y * ou; float s = step(c, q.y);
			q.y -= c * s; t.y = mix(c, t.y - c, s); cle = cle * 1.3 + vec2(0.71 * float(k), s * 3.0 + 1.0);
		}
	}
	float h1 = hash(cle + 11.0);
	float h2 = hash(cle + 23.0);
	vec2 d = min(q, t - q);
	float bord = min(d.x, d.y);
	vec2 sens = 1.0 - 2.0 * step(t * 0.5, q);
	vec2 vers = d.x < d.y ? vec2(sens.x, 0.0) : vec2(0.0, sens.y);
	float net = clamp(0.03 / px, 0.0, 1.0);
	float joint = (1.0 - smoothstep(0.007, 0.007 + px, bord)) * clamp(0.022 / px, 0.0, 1.0);
	vec2 g = vers * smoothstep(0.004, 0.012, bord) * (1.0 - smoothstep(0.012, 0.034, bord)) * 0.8 * net;

	// peinture
	vec3 c = teinte * (0.86 + 0.24 * h1);
	float ax = abs(lp.x);
	float filet = 0.0;
	if (schema == 1) {
		float e = 0.012 + px * 0.5;
		float r = 1.0 - smoothstep(-5.35 - e, -5.35 + e, lp.z + ax * 0.45);                     // nez
		r = max(r, bande(lp.z - ax * 1.1, -4.05, -3.35, e) * step(ax, 1.75) * step(-0.75, lp.y));  // chevron devant les entrées d air
		r = max(r, bande(ax - (lp.z - 1.8) * 0.10, 5.25, 6.25, e));                                // aile, bande large
		r = max(r, bande(ax - (lp.z - 1.8) * 0.10, 4.85, 5.0, e));                                 // aile, bande fine
		r = max(r, smoothstep(2.35 - e, 2.35 + e, lp.y));                                          // haut des dérives
		r = max(r, bande(lp.z - lp.y * 0.6, 2.55, 2.95, e) * step(1.0, ax) * step(ax, 3.1) * step(-0.6, lp.y) * step(lp.y, 1.7));
		r = max(r, smoothstep(3.75 - e, 3.75 + e, ax) * step(4.6, lp.z) * step(lp.y, 0.0));        // bout des plans arrière
		c = mix(c, teinte2 * (0.85 + 0.25 * h1), r);
	} else if (schema == 2) {
		c *= 0.72 + 0.55 * h2;
		float l = ax - 3.0;
		filet = bande(lp.z - 0.35 - l * 0.22, 0.0, 0.035, 0.004 + px) * step(2.4, ax) * step(ax, 5.6) * step(0.45, fract(ax * 0.62));
		filet = max(filet, step(0.94, h2) * bande(q.y / t.y, 0.42, 0.42 + 0.05 / t.y, 0.01 + px) * bande(q.x / t.x, 0.2, 0.8, 0.01) * step(NORMAL.z, 2.0));
	}
	float m = metal;
	float r0 = rugosite + (h2 - 0.5) * 0.18;

	// trappes et ouïes
	float grand = step(0.45, min(t.x, t.y));
	float trappe = step(h1, 0.30) * grand;
	float rt = bord - min(t.x, t.y) * 0.26;
	g -= vers * trappe * (1.0 - smoothstep(0.0, 0.014 + px, abs(rt))) * 0.6 * net;
	c *= 1.0 - trappe * 0.45 * (1.0 - smoothstep(0.0, 0.009 + px, abs(rt))) * net;
	float ouie = step(0.90, h1) * grand * smoothstep(0.09, 0.09 + px, bord);
	float y = fract(q.y / 0.09);
	float vu = clamp(0.045 / px, 0.0, 1.0);
	c *= 1.0 - ouie * mix(0.4, smoothstep(0.32, 0.42, y) * smoothstep(0.98, 0.88, y) * 0.88, vu);
	g.y += ouie * vu * (smoothstep(0.24, 0.36, y) - smoothstep(0.42, 0.54, y)) * 0.7;
	// rivets
	vec2 rv = vec2(fract((d.x < d.y ? q.y : q.x) / 0.11) * 0.11 - 0.055, bord - 0.045);
	float ri = (1.0 - smoothstep(0.008, 0.008 + px, length(rv))) * step(0.35, min(t.x, t.y)) * clamp(0.016 / px, 0.0, 1.0);
	c *= 1.0 - 0.5 * ri;

	// vieillissement : le métal ressort sur les arêtes et le long des joints ; crasse étirée vers l arrière
	vec2 fil = vec2(lp.x * 1.3 + lp.y * 1.9, lp.z * 0.10);
	float coule = texture(bruit, fil + 0.4).r;
	float coule2 = texture(bruit, fil * vec2(3.1, 2.0)).r;
	float sale = smoothstep(0.44, 0.78, coule * 0.6 + coule2 * 0.4) * 0.65 + smoothstep(0.55, 0.25, gros) * 0.35;
	c = mix(c, c * vec3(0.42, 0.37, 0.32), clamp(sale * usure * 1.2, 0.0, 0.85));
	c = mix(c, c * vec3(0.55, 0.47, 0.40), (1.0 - smoothstep(0.0, 0.10, bord)) * smoothstep(0.35, 0.6, moyen) * usure);
	float suie = smoothstep(3.6, 5.6, lp.z) * step(ax, 3.2);
	c *= 1.0 - 0.55 * suie * (0.5 + 0.5 * moyen);
	float ec = moyen * 0.42 + fin * 0.33 + gb.g * 0.25 + arete * 0.20 + (1.0 - smoothstep(0.0, 0.05, bord)) * 0.05;
	float seuil = mix(0.86, 0.60, usure);
	float appret = smoothstep(seuil - 0.035, seuil - 0.015, ec);
	float nu = smoothstep(seuil, seuil + 0.02, ec);
	c = mix(c, teinte * vec3(0.42, 0.38, 0.34), appret * 0.7);
	c = mix(c, vec3(0.36, 0.35, 0.34), nu * 0.85);
	m = mix(m, 0.9, nu);
	r0 = mix(r0, 0.34, nu);
	c *= 0.86 + 0.28 * gb.g;
	r0 += (gros - 0.5) * 0.25 + (0.5 - gb.g) * 0.22 + sale * 0.12;
	c *= 1.0 - 0.85 * joint;

	ALBEDO = c;
	METALLIC = clamp(m, 0.0, 1.0) * (1.0 - joint);
	ROUGHNESS = clamp(r0, 0.14, 0.95);
	EMISSION = teinte2 * filet * 5.0 + vec3(1.0, 0.75, 0.5) * touche * (0.05 + 0.95 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5)) * 0.9;
	vec2 tn = texture(metal_n, p / 0.9).rg - 0.5;
	g += vec2(-tn.x, tn.y) * 0.45 * smoothstep(0.03, 0.005, px);
	vec3 N = NORMAL;
	vec3 a1 = dFdx(VERTEX);
	vec3 a2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV);
	vec2 u2 = dFdy(UV);
	vec3 b2 = cross(a2, N);
	vec3 b1 = cross(N, a1);
	vec3 T = b2 * u1.x + b1 * u2.x;
	vec3 B = b2 * u1.y + b1 * u2.y;
	float k = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-14));
	NORMAL = normalize(N + (T * g.x + B * g.y) * k);
}
