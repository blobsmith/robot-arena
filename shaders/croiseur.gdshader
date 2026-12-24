shader_type spatial;
// Coque du croiseur ennemi : grandes tôles découpées, joints, rivets, peinture rouge écaillée, coulures vers l arrière, crasse dans les creux.
// UV en mètres ; COLOR.r = arête, COLOR.g = lumière qui atteint le creux ; la forme de la peinture vient de peinture.png (distance au contour).
uniform vec3 teinte : source_color = vec3(0.30, 0.295, 0.285);
uniform vec3 rouge = vec3(0.115, 0.013, 0.010);          // en lumière réelle, pas la couleur affichée
uniform float peint = 0.0;               // 1 : cette matière porte la peinture rouge
uniform float bandes = 0.0;              // 1 : sol du hangar, bandes jaunes
uniform float metal = 0.55;
uniform float rugosite = 0.55;
uniform float usure = 0.6;
uniform vec2 taille = vec2(6.4, 3.4);
uniform sampler2D peinture : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float touche : instance_index(0) = 0.0;
instance uniform float braise : instance_index(1) = 0.0;     // 0 à 1 : le module est presque détruit, les joints rougeoient
#ifdef TRANCHE
// morceaux du vaisseau qui explose : on ne montre qu une tranche, au bord déchiré et brûlant (voir VolCroiseur._morceaux)
instance uniform vec2 tranche : instance_index(3) = vec2(-9000.0, 9000.0);
instance uniform float chaleur : instance_index(4) = 1.0;
instance uniform float fond : instance_index(5) = 0.0;       // 0 à 1 : il se consume
#endif
varying float arete;
varying float creux;
varying vec3 lp;
varying vec3 ln;

void vertex() {
	arete = COLOR.r;
	creux = COLOR.g;
	lp = VERTEX;
	ln = NORMAL;
}

float hash(vec2 p) { return fract(sin(dot(mod(p, 977.0), vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
#ifdef TRANCHE
	float zz = lp.z + (texture(bruit, vec2(lp.x * 0.010, lp.y * 0.013)).r - 0.5) * 26.0 + (texture(bruit, vec2(lp.x * 0.026 + lp.z * 0.022, lp.y * 0.030 - lp.z * 0.017)).r - 0.5) * 7.0;
	float dech = min(zz - tranche.x, tranche.y - zz);
	float reste = texture(bruit, vec2(lp.z * 0.024, lp.x * 0.03 + lp.y * 0.04)).r - fond * 1.05;
	if (dech < 0.0 || fond > 0.0 && reste < 0.0) discard;
#endif
	vec2 p = UV;
	float px = max(length(fwidth(p)) * 0.7, 0.0005);
	float gros = texture(bruit, p * 0.021 + lp.xz * 0.003).r;
	float moyen = texture(bruit, p * 0.11 + 0.31).r;
	float fin = texture(bruit, p * 0.63 + 0.17).r;
	vec3 gb = texture(grain, p / 2.2).rgb;

	// découpe des tôles : grandes plaques, elles-mêmes recoupées au hasard
	vec2 t = taille;
	vec2 id = floor(p / t);
	vec2 q = fract(p / t) * t;
	vec2 cle = id;
	for (int k = 0; k < 3; k++) {
		if (hash(cle + float(k) * 7.3) < 0.24 + 0.16 * float(k)) break;
		float ou = 0.30 + 0.4 * hash(cle + 3.1);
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
	float net = clamp(0.10 / px, 0.0, 1.0);
	float joint = (1.0 - smoothstep(0.022, 0.022 + px, bord)) * clamp(0.075 / px, 0.0, 1.0);
	vec2 g = vers * smoothstep(0.012, 0.035, bord) * (1.0 - smoothstep(0.035, 0.10, bord)) * 0.7 * net;

	// peinture : contour du dessin, rongé par le bruit
	vec3 c = teinte * (0.86 + 0.20 * h1) * (0.86 + 0.28 * gros);
	vec2 pu = vec2((lp.z / 0.131234 + 1027.0) / 2048.0, abs(lp.x) / 0.131234 / 320.0);
	vec2 sd = texture(peinture, pu).rg * 16.0 - 8.0;      // en points : 0,13 m
	float cote = ln.y > 0.0 ? sd.r : sd.g;
	float r = 0.0;
	if (peint > 0.5) {
		float ronge = (moyen - 0.5) * 3.2 + (fin - 0.5) * 2.2;
		r = smoothstep(-0.25, 0.55, cote * 1.1 + ronge * 0.55) * smoothstep(0.10, 0.22, abs(ln.y));
		r *= 1.0 - 0.55 * smoothstep(0.64, 0.74, moyen * 0.55 + fin * 0.45) - 0.20 * smoothstep(0.52, 0.72, texture(bruit, vec2(lp.x * 0.16, lp.z * 0.02)).r);
		if (peint > 1.5) r = 1.0 - 0.5 * smoothstep(0.62, 0.74, moyen * 0.55 + fin * 0.45);
		c = mix(c, rouge * (0.72 + 0.42 * h1) * (0.80 + 0.40 * gros), r * 0.93);
	}
	float m = mix(metal, 0.12, r);
	float r0 = rugosite + (h2 - 0.5) * 0.20;

	// trappes et ouïes
	float grand = step(1.1, min(t.x, t.y));
	float trappe = step(h1, 0.28) * grand;
	float rt = bord - min(t.x, t.y) * 0.24;
	g -= vers * trappe * (1.0 - smoothstep(0.0, 0.05 + px, abs(rt))) * 0.6 * net;
	c *= 1.0 - trappe * 0.5 * (1.0 - smoothstep(0.0, 0.028 + px, abs(rt))) * net;
	float ouie = step(0.93, h1) * grand * smoothstep(0.26, 0.26 + px, bord);
	float y = fract(q.y / 0.26);
	float vu = clamp(0.13 / px, 0.0, 1.0);
	c *= 1.0 - ouie * mix(0.4, smoothstep(0.32, 0.42, y) * smoothstep(0.98, 0.88, y) * 0.85, vu);
	g.y += ouie * vu * (smoothstep(0.24, 0.36, y) - smoothstep(0.42, 0.54, y)) * 0.7;
	vec2 rv = vec2(fract((d.x < d.y ? q.y : q.x) / 0.32) * 0.32 - 0.16, bord - 0.13);
	float ri = (1.0 - smoothstep(0.022, 0.022 + px, length(rv))) * step(0.9, min(t.x, t.y)) * clamp(0.045 / px, 0.0, 1.0);
	c *= 1.0 - 0.45 * ri;

	if (bandes > 0.5) {                  // sol du hangar : lignes jaunes usées et zone d envol
		float a = abs(fract((lp.z - 7.9) / 8.05) - 0.5) * 8.05;
		float l = 1.0 - smoothstep(0.16, 0.16 + px, a);
		float b = 1.0 - smoothstep(0.14, 0.14 + px, abs(lp.x - 21.4));
		float j = max(l, b) * step(0.7, ln.y) * smoothstep(0.75, 0.55, moyen * 0.5 + fin * 0.5);
		c = mix(c, vec3(0.72, 0.36, 0.04), j * 0.85);
	}

	// vieillissement
	vec2 fil = vec2(lp.x * 0.42 + lp.y * 0.61, lp.z * 0.030);
	float coule = texture(bruit, fil + 0.4).r;
	float coule2 = texture(bruit, fil * vec2(3.1, 2.0)).r;
	float sale = smoothstep(0.46, 0.80, coule * 0.6 + coule2 * 0.4) * 0.7 + smoothstep(0.55, 0.25, gros) * 0.35;
	c = mix(c, c * vec3(0.42, 0.37, 0.33), clamp(sale * usure * 1.1, 0.0, 0.8));
	c = mix(c, c * vec3(0.52, 0.45, 0.39), (1.0 - smoothstep(0.0, 0.34, bord)) * smoothstep(0.35, 0.6, moyen) * usure);
	float suie = smoothstep(88.0, 116.0, lp.z);
	c *= 1.0 - 0.45 * suie * (0.5 + 0.5 * moyen);
	float ec = moyen * 0.36 + fin * 0.36 + gb.g * 0.28 + arete * 0.17 + (1.0 - smoothstep(0.0, 0.16, bord)) * 0.05;
	float seuil = mix(0.86, 0.62, usure);
	float nu = smoothstep(seuil, seuil + 0.03, ec);
	c = mix(c, vec3(0.26, 0.255, 0.245), nu * 0.65);
	m = mix(m, 0.9, nu);
	r0 = mix(r0, 0.36, nu);
	c *= 0.84 + 0.32 * gb.g;
	r0 += (gros - 0.5) * 0.25 + (0.5 - gb.g) * 0.22 + sale * 0.12;
	c *= 1.0 - 0.82 * joint;
	float ao = smoothstep(0.05, 0.85, creux);
	c *= mix(vec3(0.30, 0.27, 0.25), vec3(1.0), ao);

	ALBEDO = c;
	METALLIC = clamp(m, 0.0, 1.0) * (1.0 - joint);
	ROUGHNESS = clamp(r0, 0.16, 0.95);
	AO = mix(0.25, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
	SPECULAR = 0.5 * ao;
	float feu = smoothstep(0.30, 0.0, bord) * smoothstep(0.75 - braise * 0.35, 0.95 - braise * 0.35, moyen * 0.6 + gros * 0.4) * braise;
	EMISSION = vec3(1.0, 0.22, 0.05) * feu * 5.0 + vec3(1.0, 0.6, 0.35) * touche * (0.04 + 0.5 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5));
	vec2 tn = texture(metal_n, p / 1.7).rg - 0.5;
	g += vec2(-tn.x, tn.y) * 0.5 * smoothstep(0.05, 0.008, px);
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
#ifdef TRANCHE
	float br = smoothstep(5.0, 0.0, dech) + (fond > 0.0 ? smoothstep(0.10, 0.0, reste) : 0.0);
	EMISSION += vec3(1.0, 0.20, 0.035) * br * br * (0.4 + 1.2 * fin) * 6.4 * chaleur;
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.012);
		METALLIC = 0.0;
		ROUGHNESS = 0.95;
		EMISSION += vec3(1.0, 0.16, 0.03) * smoothstep(0.50, 0.72, moyen * 0.6 + gros * 0.4) * 1.6 * chaleur;
	}
#endif
}
