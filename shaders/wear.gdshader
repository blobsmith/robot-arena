shader_type spatial;
// Tôle peinte, métal ou caoutchouc sans texture fournie : même usure que les bâtiments (building_skin), à partir d une couleur.
// Couleur de sommet rouge = arête (la peinture y part en premier), blanc par défaut sur les formes simples = pas d arête.

uniform vec3 teinte : source_color = vec3(0.8);
uniform float metal = 0.1;
uniform float rugosite = 0.5;
uniform float ecaille = 1.0;        // peinture qui s écaille (0 : jamais)
uniform float poussiereux = 0.7;    // poussière sur le dessus
uniform float echelle = 1.0;         // détails de l usure plus fins sur les petits objets
uniform vec2 brule = vec2(-1000.0, -999.0);   // suie : noir sous la hauteur x, propre au-dessus de y (pièce au repos)
uniform vec3 poussiere : source_color = vec3(0.45);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;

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

void fragment() {
	vec3 a = abs(ln);
	vec2 p = a.y > a.x && a.y > a.z ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	p *= echelle;
	float gros = texture(bruit, p * 0.13).r;
	float moyen = texture(bruit, p * 0.5 + 0.31).r;
	float fin = texture(bruit, p * 2.3 + 0.17).r;
	float brosse = texture(bruit, vec2(p.x * 0.35, p.y * 5.0)).r;
	float coule = texture(bruit, vec2(p.x * 1.3, p.y * 0.07) + 0.5).r;

	vec3 c = teinte * mix(0.6, 1.12, smoothstep(0.25, 0.75, gros * 0.6 + moyen * 0.4));
	c *= mix(1.0, 0.55, smoothstep(0.54, 0.78, coule) * (1.0 - abs(haut)));
	c *= 0.88 + 0.24 * fin;

	float seuil = mix(0.66, 0.40, arete);
	float e = moyen * 0.55 + fin * 0.45;
	float rouille = smoothstep(0.0, 0.08, e - seuil + 0.045) * ecaille;
	float nu = smoothstep(0.0, 0.04, e - seuil) * ecaille;
	c = mix(c, vec3(0.16, 0.07, 0.035), rouille * 0.8);
	c = mix(c, vec3(0.30, 0.29, 0.28) * (0.7 + 0.6 * brosse), nu * 0.85);
	float suie = 1.0 - smoothstep(brule.x, brule.y, lp.y + (gros - 0.5) * 2.2 + (coule - 0.5) * 1.6);
	c = mix(c, vec3(0.018, 0.016, 0.015) * (0.6 + fin), suie * 0.93);
	float m = mix(metal, 0.8, nu) * (1.0 - suie * 0.8);
	float rug = mix(rugosite + (gros - 0.5) * 0.45 + (brosse - 0.5) * 0.2, 0.3 + 0.3 * brosse, nu);
	rug = mix(rug, 0.9, rouille * (1.0 - nu));

	rug = mix(rug, 0.8, suie);

	float sale = smoothstep(0.3, 0.95, haut) * smoothstep(0.25, 0.65, gros * 0.5 + fin * 0.5) * poussiereux;
	sale = max(sale, smoothstep(0.5, 0.8, gros * 0.5 + moyen * 0.5) * 0.3 * poussiereux);
	ALBEDO = mix(c, poussiere, sale);
	METALLIC = m * (1.0 - sale);
	ROUGHNESS = clamp(mix(rug, 0.95, sale), 0.06, 0.95);
	SPECULAR = 0.6;

	// tôle légèrement bosselée (sans tangentes : les formes du décor n en ont pas toutes)
	float h = (moyen * 0.010 + fin * 0.003 - nu * 0.002) * smoothstep(60.0, 15.0, -VERTEX.z) / (echelle * echelle);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
