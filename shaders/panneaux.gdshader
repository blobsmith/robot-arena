shader_type spatial;
// Béton et titane des bâtiments lunaires : grands panneaux décalés, joints creusés, boulons, teintes un peu différentes,
// coulures, arêtes usées et poussière. Grain du béton, rayures du métal et pores : assets/matieres. genre : 0 panneaux, 1 bandes de danger, 2 cellules solaires, 3 caillebotis.
// Couleur de sommet rouge = arête.

uniform int genre = 0;
uniform vec3 teinte : source_color = vec3(0.6);
uniform vec3 teinte2 : source_color = vec3(0.05);
uniform float echelle = 1.0;              // engins géants (station orbitale) : tout le dessin est agrandi
uniform float metal = 0.15;
uniform float rugosite = 0.6;
uniform vec2 taille = vec2(2.4, 1.6);    // taille d un panneau en mètres
uniform float rayon = 0.0;               // > 0 : mur rond autour de l axe Y, déroulé à ce rayon
uniform float ecaille = 0.6;
uniform float poussiereux = 0.6;
uniform vec3 poussiere : source_color = vec3(0.55);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;    // R béton, V rayures, B pores
uniform sampler2D beton_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 lp;
varying vec3 ln;
varying float haut;
varying float arete;

void vertex() {
	lp = VERTEX / echelle;
	ln = NORMAL;
	haut = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	arete = COLOR.r * (1.0 - COLOR.g);
}

// pente (mètre par mètre) lue dans une image de relief, x vers la droite, y vers le bas de l image
vec2 pente(vec3 t) {
	vec2 r = t.rg * 2.0 - 1.0;
	return vec2(-r.x, r.y) / sqrt(max(1.0 - dot(r, r), 0.1));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 a = abs(ln);
	vec2 p = a.y > 0.75 ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	if (rayon > 0.0) p = vec2(atan(lp.x, lp.z) * rayon, lp.y - length(lp.xz));
	float px = length(fwidth(p));
	float gros = texture(bruit, p * 0.09).r;
	float moyen = texture(bruit, p * 0.43 + 0.31).r;
	float fin = texture(bruit, p * 2.1 + 0.17).r;
	vec3 gb = texture(grain, p / 2.5).rgb;
	float raye = texture(grain, p / 1.2 + 0.2).g;
	float est_metal = smoothstep(0.3, 0.5, metal);
	float coule = texture(bruit, vec2(p.x * 0.9, p.y * 0.05) + 0.5).r;

	vec3 c = teinte;
	vec2 g = vec2(0.0);       // pente de la surface
	float m = metal;
	float r = rugosite;
	float joint = 0.0;
	if (genre == 1) {
		float s = fract((p.x + p.y) / taille.x);
		float w = clamp(px / taille.x, 0.001, 0.5);
		c = mix(teinte2, teinte, smoothstep(0.5 - w, 0.5 + w, s) - smoothstep(1.0 - w, 1.0, s));
	} else if (genre == 2) {
		vec2 q = abs(fract(p / taille) - 0.5);
		float l = smoothstep(0.47, 0.485, max(q.x, q.y));
		vec2 f = abs(fract(p / taille * vec2(1.0, 5.0)) - 0.5);
		l = max(l, 0.35 * smoothstep(0.46, 0.5, f.y) * (1.0 - smoothstep(0.02, 0.12, px)));
		c = mix(teinte * (0.75 + 0.5 * hash(floor(p / taille))), vec3(0.45, 0.48, 0.52), l);
	} else if (genre == 3) {
		vec2 q = abs(fract(p / taille) - 0.5);
		float trou = 1.0 - smoothstep(0.32, 0.38, max(q.x, q.y));
		trou *= 1.0 - smoothstep(0.1, 0.5, px / taille.x);
		c = mix(c, teinte2, trou);
	} else {
		// plaques alignées ; certaines sont coupées en deux, en long ou en large
		vec2 f = p / taille;
		vec2 id = floor(f);
		vec2 q = fract(f);
		vec2 t = taille;
		float ch = hash(id + 3.7);
		if (ch > 0.70) { id.x += 0.5 * step(0.5, q.x); q.x = fract(q.x * 2.0); t.x *= 0.5; }
		else if (ch < 0.22) { id.y += 0.5 * step(0.5, q.y); q.y = fract(q.y * 2.0); t.y *= 0.5; }
		vec2 sens = 1.0 - 2.0 * step(vec2(0.5), q);
		vec2 d = min(q, 1.0 - q) * t;
		float bord = min(d.x, d.y);
		vec2 vers = d.x < d.y ? vec2(sens.x, 0.0) : vec2(0.0, sens.y);
		float w = max(px, 0.004);
		float net = min(1.0, 0.03 / px);
		joint = (1.0 - smoothstep(0.009, 0.009 + w, bord)) * min(1.0, 0.018 / px);
		float u = clamp((bord - 0.007) / 0.022, 0.0, 1.0);
		g += vers * u * (1.0 - u) * 3.4 * net;                                      // chanfrein du bord
		// plaque rapportée, en retrait, sur quelques panneaux
		float trappe = step(0.86, hash(id + 1.3)) * step(0.9, min(t.x, t.y));
		float rt = bord - 0.17;
		g -= vers * trappe * (1.0 - smoothstep(0.0, 0.014 + w, abs(rt))) * 0.9 * net;
		c *= mix(1.0, 0.9, trappe * step(0.0, rt));
		// boulons aux coins : tête bombée à six pans
		vec2 bc = d - vec2(0.085);
		float b = length(bc);
		float an = atan(bc.y, bc.x);
		float rb = 0.021 * (1.0 + 0.05 * cos(an * 6.0));
		float la = step(0.7, t.x) * step(0.7, t.y);
		float boulon = (1.0 - smoothstep(rb, rb + w, b)) * la;
		g -= sens * (bc / max(b, 0.001)) * boulon * smoothstep(rb * 0.45, rb, b) * 1.1 * net;
		float cerne = (1.0 - smoothstep(rb, rb + 0.016 + w, b)) * (1.0 - boulon) * la;
		c *= 0.90 + 0.18 * hash(id);
		c *= 1.0 - 0.45 * cerne;
		c = mix(c, c * 0.8, boulon);
		m = mix(m, 0.6, boulon);
		c *= mix(1.0, 0.72, (1.0 - smoothstep(0.0, 0.22, bord)) * smoothstep(0.35, 0.65, moyen));   // crasse le long des joints
		// chaque plaque est posée un peu de travers : elle ne renvoie pas la lumière comme sa voisine
		g += (vec2(hash(id + 9.1), hash(id + 4.4)) - 0.5) * 0.022;
		r += (hash(id + 5.0) - 0.5) * 0.16;
	}
	c *= mix(0.72, 1.12, smoothstep(0.25, 0.75, gros * 0.6 + moyen * 0.4));
	c *= mix(1.0, 0.62, smoothstep(0.55, 0.8, coule) * (1.0 - abs(haut)));
	c *= mix(0.55 + 0.9 * gb.r, 0.82 + 0.36 * raye, est_metal);
	c *= 1.0 - 0.55 * gb.b * (1.0 - est_metal);
	float e = moyen * 0.62 + fin * 0.2 + mix(gb.r, raye, est_metal) * 0.18;
	float nu = smoothstep(0.0, 0.05, e - mix(0.7, 0.44, arete)) * ecaille;
	c = mix(c, vec3(0.34, 0.33, 0.32), nu * 0.8);
	m = mix(m, 0.7, nu);
	r = mix(r + (gros - 0.5) * 0.3, 0.42, nu);
	r += (0.5 - raye) * 0.35 * est_metal + (gb.r - 0.5) * 0.3 * (1.0 - est_metal);
	c = mix(c, c * 0.16, joint);
	float sale = smoothstep(0.35, 0.95, haut) * smoothstep(0.2, 0.85, gros * 0.55 + moyen * 0.33 + fin * 0.12) * poussiereux;
	sale = max(sale, smoothstep(0.5, 0.8, gros * 0.5 + moyen * 0.5) * 0.25 * poussiereux);
	// poussière projetée au pied des murs
	sale = max(sale, smoothstep(1.3, -0.1, lp.y + (moyen - 0.5) * 1.6) * (1.0 - abs(haut)) * 0.75 * poussiereux);
	ALBEDO = mix(c, poussiere, sale);
	METALLIC = m * (1.0 - sale) * (1.0 - joint);
	ROUGHNESS = clamp(mix(r, 0.95, sale), 0.08, 1.0);
	SPECULAR = 0.55;

	// relief : grain de la matière, puis joints et boulons calculés, posés dans le plan du mur
	float loin = smoothstep(70.0, 18.0, -VERTEX.z);
	if (genre != 2) g += mix(pente(texture(beton_n, p / 2.5).rgb) * 0.8, pente(texture(metal_n, p / 1.2).rgb) * 0.7, est_metal) * loin * (1.0 - 0.6 * sale);
	vec3 nn = normalize(ln);
	vec3 ax;
	vec3 ay;
	if (rayon > 0.0) {
		ax = normalize(vec3(lp.z, 0.0, -lp.x) + 0.0001);
		ay = cross(nn, ax);
		ay *= ay.y < 0.0 ? -1.0 : 1.0;
	} else if (a.y > 0.75) { ax = vec3(1.0, 0.0, 0.0); ay = vec3(0.0, 0.0, 1.0); }
	else if (a.x > a.z) { ax = vec3(0.0, 0.0, 1.0); ay = vec3(0.0, 1.0, 0.0); }
	else { ax = vec3(1.0, 0.0, 0.0); ay = vec3(0.0, 1.0, 0.0); }
	vec3 dn = -(ax * g.x + ay * g.y);
	dn -= nn * dot(dn, nn);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(dn, 0.0)).xyz);
}
