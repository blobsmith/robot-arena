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
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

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
	float raye = texture(grain, p / 1.2).g;
	float brosse = mix(texture(bruit, vec2(p.x * 0.35, p.y * 5.0)).r, raye, 0.6);
	float coule = texture(bruit, vec2(p.x * 1.3, p.y * 0.07) + 0.5).r;

	vec3 c = teinte * mix(0.6, 1.12, smoothstep(0.25, 0.75, gros * 0.6 + moyen * 0.4));
	c *= mix(1.0, 0.55, smoothstep(0.54, 0.78, coule) * (1.0 - abs(haut)));
	c *= (0.92 + 0.16 * fin) * (0.8 + 0.4 * raye);

	float seuil = mix(0.66, 0.40, arete);
	float e = moyen * 0.52 + fin * 0.33 + raye * 0.15;
	float rouille = smoothstep(0.0, 0.08, e - seuil + 0.045) * ecaille;
	float nu = smoothstep(0.0, 0.04, e - seuil) * ecaille;
	c = mix(c, vec3(0.16, 0.07, 0.035), rouille * 0.8);
	c = mix(c, vec3(0.30, 0.29, 0.28) * (0.7 + 0.6 * brosse), nu * 0.85);
	float suie = 1.0 - smoothstep(brule.x, brule.y, lp.y + (gros - 0.5) * 2.2 + (coule - 0.5) * 1.6);
	c = mix(c, vec3(0.018, 0.016, 0.015) * (0.6 + fin), suie * 0.93);
	float m = mix(metal, 0.8, nu) * (1.0 - suie * 0.8);
	float rug = mix(rugosite + (0.5 - raye) * 0.3 + (gros - 0.5) * 0.45 + (brosse - 0.5) * 0.2, 0.3 + 0.3 * brosse, nu);
	rug = mix(rug, 0.9, rouille * (1.0 - nu));

	rug = mix(rug, 0.8, suie);

	float sale = smoothstep(0.3, 0.95, haut) * smoothstep(0.25, 0.65, gros * 0.5 + fin * 0.5) * poussiereux;
	sale = max(sale, smoothstep(0.5, 0.8, gros * 0.5 + moyen * 0.5) * 0.3 * poussiereux);
	ALBEDO = mix(c, poussiere, sale);
	METALLIC = m * (1.0 - sale);
	ROUGHNESS = clamp(mix(rug, 0.95, sale), 0.06, 0.95);
	SPECULAR = 0.6;

	// rayures, petits coups et tôle à peine bosselée
	vec2 t = texture(metal_n, p / 1.2).rg * 2.0 - 1.0;
	vec2 g = vec2(-t.x, t.y) * mix(0.55, 1.0, nu) * smoothstep(60.0, 15.0, -VERTEX.z) * (1.0 - 0.6 * sale);
	vec3 ax = a.x > a.y && a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 ay = a.y > a.x && a.y > a.z ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 nn = normalize(ln);
	vec3 dn = -(ax * g.x + ay * g.y);
	dn -= nn * dot(dn, nn);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(dn, 0.0)).xyz);
}
