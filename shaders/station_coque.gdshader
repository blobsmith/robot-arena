shader_type spatial;
// Coque de la station : tôles de toutes tailles découpées les unes dans les autres, joints creusés, ouïes, trappes, coulures,
// teintes et éclats différents d une tôle à l autre, et rangées de petits hublots allumés qui donnent l échelle.
// UV en mètres (voir StationOrbitale._tri). Couleur de sommet rouge = arête.

uniform vec3 teinte : source_color = vec3(0.4);
uniform float metal = 0.6;
uniform float rugosite = 0.45;
uniform vec2 taille = vec2(14.0, 9.0);   // plus grande tôle, en mètres
uniform float hublots = 0.0;             // part des tôles percées de hublots
uniform float contraste = 1.0;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying float arete;
varying vec3 lp;

void vertex() {
	arete = COLOR.r;
	lp = VERTEX;
}

float hash(vec2 p) { return fract(sin(dot(mod(p, 977.0), vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = UV;
	float px = max(length(fwidth(p)) * 0.7, 0.001);
	float gros = texture(bruit, p * 0.017 + lp.xz * 0.003).r;
	float moyen = texture(bruit, p * 0.07 + 0.31).r;
	float fin = texture(bruit, p * 0.33 + 0.17).r;
	vec3 gb = texture(grain, p / 5.0).rgb;

	// découpe : chaque tôle est coupée en deux, plusieurs fois, au hasard
	vec2 t = taille;
	vec2 id = floor(p / t);
	vec2 q = fract(p / t) * t;
	vec2 cle = id;
	for (int k = 0; k < 4; k++) {
		if (hash(cle + float(k) * 7.3) < 0.26 + 0.10 * float(k)) break;
		float ou = 0.3 + 0.4 * step(0.5, hash(cle + 3.1)) * step(0.4, hash(cle + 5.7)) + 0.2 * step(0.75, hash(cle + 8.8));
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
	float h3 = hash(cle + 37.0);
	vec2 d = min(q, t - q);
	float bord = min(d.x, d.y);
	vec2 sens = 1.0 - 2.0 * step(t * 0.5, q);
	vec2 vers = d.x < d.y ? vec2(sens.x, 0.0) : vec2(0.0, sens.y);
	float net = clamp(0.25 / px, 0.0, 1.0);
	float joint = (1.0 - smoothstep(0.045, 0.045 + px, bord)) * clamp(0.13 / px, 0.0, 1.0);
	vec2 g = vers * smoothstep(0.03, 0.08, bord) * (1.0 - smoothstep(0.08, 0.22, bord)) * 0.9 * net;

	vec3 c = teinte;
	float m = metal;
	float r = rugosite;
	// tôles : plus claires, plus sombres, brûlées, quelques unes peintes
	c *= mix(1.0, 0.50 + 0.85 * h1, contraste);
	c = mix(c, teinte * vec3(0.26, 0.28, 0.32), step(0.86, h2) * contraste);
	c = mix(c, teinte * vec3(1.10, 0.86, 0.62), step(h3, 0.10) * 0.6 * contraste);
	r += (h3 - 0.5) * 0.30;
	m = mix(m, 0.9, step(0.7, h3) * 0.6);
	g += (vec2(h1, h2) - 0.5) * 0.035;      // posée un peu de travers : elle accroche autrement la lumière

	// ouïes et gorges sur certaines tôles
	float dedans = smoothstep(0.35, 0.35 + px, bord);
	float ouie = step(0.62, h2) * step(h2, 0.76) * dedans;
	float y = fract(q.y / 0.55);
	float fond = smoothstep(0.32, 0.42, y) * smoothstep(0.98, 0.88, y);
	float vu = clamp(0.28 / px, 0.0, 1.0);
	c *= 1.0 - ouie * mix(0.45, fond * 0.85, vu);
	g.y += ouie * vu * (smoothstep(0.24, 0.36, y) - smoothstep(0.42, 0.54, y)) * 0.8;
	// trappe en relief au milieu d autres tôles
	float trappe = step(0.42, h1) * step(h1, 0.62) * step(2.4, min(t.x, t.y));
	float rt = bord - min(t.x, t.y) * 0.24;
	g -= vers * trappe * (1.0 - smoothstep(0.0, 0.10 + px, abs(rt))) * 0.7 * net;
	c *= 1.0 - trappe * 0.35 * (1.0 - smoothstep(0.0, 0.07 + px, abs(rt))) * net;
	c *= 1.0 - trappe * 0.16 * step(0.0, rt);
	// rivets le long des bords
	vec2 rv = vec2(fract((d.x < d.y ? q.y : q.x) / 0.6) * 0.6 - 0.3, bord - 0.32);
	float ri = (1.0 - smoothstep(0.045, 0.045 + px, length(rv))) * step(1.6, min(t.x, t.y)) * clamp(0.09 / px, 0.0, 1.0);
	c *= 1.0 - 0.4 * ri;

	// hublots : rangées de petites fenêtres, chacune sa lumière
	vec3 lueur = vec3(0.0);
	float perce = step(1.0 - hublots, hash(cle + 51.0)) * step(2.2, t.x) * step(1.8, t.y);
	if (perce > 0.5) {
		vec2 pas = vec2(1.5, 2.6);
		vec2 nb = max(floor((t - 0.9) / pas), 1.0);
		vec2 w = (q - (t - nb * pas) * 0.5) / pas;
		vec2 iw = floor(w);
		float bon = step(0.0, w.x) * step(w.x, nb.x) * step(0.0, w.y) * step(w.y, nb.y);
		vec2 e = abs(fract(w) - 0.5) * pas - vec2(0.42, 0.62);
		float dist = max(e.x, e.y);
		float vitre = (1.0 - smoothstep(-px * 0.5, px * 0.5, dist)) * bon;
		float cadre = (1.0 - smoothstep(0.10, 0.10 + px, dist)) * bon;
		vitre = mix(vitre, bon * 0.27, smoothstep(0.6, 1.6, px));      // de très loin, une lueur moyenne
		float a = hash(iw + cle * 3.0);
		float s = hash(iw * 1.7 + cle);
		float allume = mix(step(0.42, a), 0.55, smoothstep(0.8, 2.0, px));
		vec3 ton = mix(vec3(1.0, 0.70, 0.40), vec3(0.80, 0.90, 1.0), step(0.62, hash(cle + 71.0)));
		float store = mix(1.0, step(0.35, fract((q.y) * 6.0)), step(0.8, s) * step(px, 0.08));
		float bas = mix(0.55, 1.0, smoothstep(-0.6, 0.5, (fract(w.y) - 0.5) * pas.y));      // plus clair vers le plafond
		lueur = ton * vitre * allume * (0.5 + 1.1 * s) * store * bas * 3.6;
		c = mix(c, c * 0.35, cadre * (1.0 - vitre));
		c = mix(c, vec3(0.015), vitre);
		r = mix(r, 0.08, vitre);
		m = mix(m, 0.0, vitre);
		g *= 1.0 - cadre;
	}

	// vieillissement : coulures sous les joints, suie en grandes plages, éclats sur les arêtes
	float coule = texture(bruit, vec2(p.x * 0.30, p.y * 0.012) + 0.5).r;
	c *= mix(1.0, 0.55, smoothstep(0.52, 0.80, coule));
	c *= mix(0.55, 1.15, smoothstep(0.25, 0.75, gros * 0.55 + moyen * 0.45));
	c *= mix(1.0, 0.70, (1.0 - smoothstep(0.0, 0.9, bord)) * smoothstep(0.35, 0.65, moyen));
	c *= 0.80 + 0.40 * gb.g;
	float nu = smoothstep(0.50, 0.62, moyen * 0.4 + fin * 0.35 + gb.g * 0.25 + arete * 0.18 - 0.06);
	c = mix(c, vec3(0.46, 0.45, 0.43), nu * 0.45);
	m = mix(m, 0.9, nu * 0.6);
	r = mix(r, 0.30, nu * 0.6) + (gros - 0.5) * 0.25 + (0.5 - gb.g) * 0.25;
	c *= 1.0 - 0.88 * joint;

	ALBEDO = c;
	METALLIC = clamp(m, 0.0, 1.0) * (1.0 - joint);
	ROUGHNESS = clamp(r, 0.10, 0.95);
	SPECULAR = 0.55;
	EMISSION = lueur;
	vec2 tn = texture(metal_n, p / 3.0).rg - 0.5;
	g += vec2(-tn.x, tn.y) * 0.5 * smoothstep(0.12, 0.02, px);
	// repère de la surface, tiré des UV
	vec3 N = NORMAL;
	vec3 a1 = dFdx(VERTEX);
	vec3 a2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV);
	vec2 u2 = dFdy(UV);
	vec3 b2 = cross(a2, N);
	vec3 b1 = cross(N, a1);
	vec3 T = b2 * u1.x + b1 * u2.x;
	vec3 B = b2 * u1.y + b1 * u2.y;
	float k = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	NORMAL = normalize(N * sign(dot(cross(T, B), N) * dot(cross(T, B), N) + 1.0) + (T * g.x + B * g.y) * k);
}
