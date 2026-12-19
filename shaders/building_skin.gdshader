shader_type spatial;
render_mode cull_back;
// Bâtiments peints : la texture fournie, plus ce qui la fait paraître réelle de près et au soleil :
// peinture satinée ou usée par endroits, métal nu brossé, grain fin, coulures sombres, poussière sur le dessus.

uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D matiere : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumieres : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 poussiere : source_color = vec3(0.45, 0.45, 0.46);

varying vec3 lp;   // position et normale de la pièce (et non du monde : une porte qui coulisse garde son usure)
varying vec3 ln;
varying float haut;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	haut = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 a = abs(ln);
	vec2 p = a.y > a.x && a.y > a.z ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	float gros = texture(bruit, p * 0.11).r;
	float moyen = texture(bruit, p * 0.43 + 0.31).r;
	float fin = texture(bruit, p * 2.3 + 0.17).r;
	float brosse = texture(bruit, vec2(p.x * 0.35, p.y * 5.0)).r;      // fines rayures
	float coule = texture(bruit, vec2(p.x * 1.3, p.y * 0.07) + 0.5).r;  // coulures verticales

	vec3 c = texture(couleur, UV).rgb;
	vec3 orm = texture(matiere, UV).rgb;
	// couleurs moins vives et moins égales
	float gris = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(gris), c, 0.84);
	c *= mix(0.62, 1.12, smoothstep(0.25, 0.75, gros * 0.6 + moyen * 0.4));
	c *= mix(1.0, 0.6, smoothstep(0.56, 0.8, coule) * (1.0 - abs(haut)));
	c *= 0.9 + 0.2 * fin;

	// la peinture part surtout le long des joints et des rivets (creux de la texture, vus flous) : métal nu, brillant
	float joint = smoothstep(0.03, 0.22, 1.0 - textureLod(matiere, UV, 4.0).r);
	float eclat = texture(bruit, p * 1.15 + 0.71).r;
	float nu = smoothstep(0.0, 0.05, eclat * 0.6 + fin * 0.4 - mix(0.76, 0.585, joint));
	c = mix(c, vec3(0.36, 0.35, 0.34) * (0.8 + 0.4 * brosse), nu * 0.7);
	float metal = mix(orm.b * 0.45, 0.85, nu);
	// peinture satinée, ternie par plaques
	float rug = orm.g + (gros - 0.5) * 0.7 + (brosse - 0.5) * 0.25 - 0.14;
	rug = mix(rug, 0.3 + 0.25 * brosse, nu);

	float sale = smoothstep(0.35, 0.95, haut) * smoothstep(0.3, 0.7, gros * 0.5 + fin * 0.5) * 0.7;
	c = mix(c, poussiere, sale);
	ALBEDO = c;
	METALLIC = metal * (1.0 - sale);
	ROUGHNESS = clamp(mix(rug, 0.95, sale), 0.16, 0.95);
	SPECULAR = 0.6;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.4;

	// joints et rivets plus creusés, tôle très légèrement bosselée
	vec3 n = texture(relief, UV).rgb;
	n.xy = (n.xy - 0.5) * 2.4 + 0.5;
	n.xy += (vec2(fin, texture(bruit, p * 2.3 + 0.67).r) - 0.5) * 0.10 + (vec2(moyen, gros) - 0.5) * 0.09;
	NORMAL_MAP = n;
	EMISSION = texture(lumieres, UV).rgb * 1.5;
}
