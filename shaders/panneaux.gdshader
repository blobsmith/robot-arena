shader_type spatial;
// Béton et titane des bâtiments lunaires : grands panneaux décalés, joints creusés, boulons, teintes un peu différentes,
// coulures, arêtes usées et poussière. genre : 0 panneaux, 1 bandes de danger, 2 cellules solaires, 3 caillebotis.
// Couleur de sommet rouge = arête.

uniform int genre = 0;
uniform vec3 teinte : source_color = vec3(0.6);
uniform vec3 teinte2 : source_color = vec3(0.05);
uniform float metal = 0.15;
uniform float rugosite = 0.6;
uniform vec2 taille = vec2(2.4, 1.6);    // taille d un panneau en mètres
uniform float rayon = 0.0;               // > 0 : mur rond autour de l axe Y, déroulé à ce rayon
uniform float ecaille = 0.6;
uniform float poussiereux = 0.6;
uniform vec3 poussiere : source_color = vec3(0.55);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 lp;
varying vec3 ln;
varying float haut;
varying float arete;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	haut = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	arete = COLOR.r * (1.0 - COLOR.g);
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
	float coule = texture(bruit, vec2(p.x * 0.9, p.y * 0.05) + 0.5).r;

	vec3 c = teinte;
	float h = 0.0;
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
		h = -l * 0.004;
	} else if (genre == 3) {
		vec2 q = abs(fract(p / taille) - 0.5);
		float trou = 1.0 - smoothstep(0.32, 0.38, max(q.x, q.y));
		trou *= 1.0 - smoothstep(0.1, 0.5, px / taille.x);
		c = mix(c, teinte2, trou);
		h = -trou * 0.03;
	} else {
		vec2 g = p / taille;
		g.x += 0.5 * mod(floor(g.y), 2.0) + 0.13 * floor(g.y);
		vec2 id = floor(g);
		// un panneau sur trois est coupé en deux
		float coupe = step(0.66, hash(id + 3.7));
		vec2 q = fract(g);
		vec2 t = taille;
		if (coupe > 0.5) { q.x = fract(q.x * 2.0); t.x *= 0.5; id.x += 0.5 * step(0.5, fract(g.x)); }
		vec2 d = min(q, 1.0 - q) * t;
		float bord = min(d.x, d.y);
		float w = max(px, 0.012);
		joint = (1.0 - smoothstep(0.018, 0.018 + w, bord)) * min(1.0, 0.03 / px);
		float chanfrein = smoothstep(0.018, 0.06, bord);
		// boulons aux coins
		float b = length(d - vec2(0.13));
		float boulon = (1.0 - smoothstep(0.028, 0.028 + w, b)) * step(0.7, t.x) * step(0.7, t.y);
		c *= 0.86 + 0.26 * hash(id);
		c = mix(c, c * 0.45, boulon * 0.7);
		c *= mix(1.0, 0.8, (1.0 - smoothstep(0.02, 0.35, bord)) * smoothstep(0.35, 0.65, moyen));   // crasse le long des joints
		h = (chanfrein - 1.0) * 0.02 + boulon * 0.012 + (hash(id + 9.1) - 0.5) * 0.004;
		r += (hash(id + 5.0) - 0.5) * 0.16;
	}
	c *= mix(0.72, 1.12, smoothstep(0.25, 0.75, gros * 0.6 + moyen * 0.4));
	c *= mix(1.0, 0.62, smoothstep(0.55, 0.8, coule) * (1.0 - abs(haut)));
	c *= 0.9 + 0.2 * fin;
	float e = moyen * 0.72 + fin * 0.28;
	float nu = smoothstep(0.0, 0.05, e - mix(0.7, 0.44, arete)) * ecaille;
	c = mix(c, vec3(0.34, 0.33, 0.32), nu * 0.8);
	m = mix(m, 0.7, nu);
	r = mix(r + (gros - 0.5) * 0.3, 0.42, nu);
	c = mix(c, c * 0.16, joint);
	float sale = smoothstep(0.35, 0.95, haut) * smoothstep(0.2, 0.85, gros * 0.55 + moyen * 0.33 + fin * 0.12) * poussiereux;
	sale = max(sale, smoothstep(0.5, 0.8, gros * 0.5 + moyen * 0.5) * 0.25 * poussiereux);
	ALBEDO = mix(c, poussiere, sale);
	METALLIC = m * (1.0 - sale) * (1.0 - joint);
	ROUGHNESS = clamp(mix(r, 0.95, sale), 0.08, 1.0);
	SPECULAR = 0.55;

	h += (moyen * 0.008 + fin * 0.003) * (genre == 2 ? 0.2 : 1.0);
	h *= smoothstep(90.0, 20.0, -VERTEX.z);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
