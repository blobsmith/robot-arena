shader_type spatial;
// Blindage du boss : ses propres textures peintes (couleur, relief, matière, lumières), plus ce qu on voit de près :
// grain du métal et rayures fines. Chaque pièce peut s éteindre (feu) et clignoter quand on la touche (touche).
render_mode cull_back;

uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D matiere : filter_linear_mipmap_anisotropic, repeat_enable;      // R creux, V rugosité, B métal
uniform sampler2D lumieres : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float gain = 1.0;
uniform float metal = 0.62;
uniform float finesse = 30.0;
uniform vec3 lueur : source_color = vec3(1.0, 0.72, 0.62);
uniform float lueur_e = 0.95;
instance uniform float touche = 0.0;
instance uniform float feu = 1.0;

void fragment() {
	vec2 uv = UV * finesse;
	vec3 c = texture(couleur, UV).rgb * gain;
	vec3 mt = texture(matiere, UV).rgb;
	float raye = texture(grain, uv).g;
	float tache = texture(bruit, uv * 0.31).r;
	float pres = smoothstep(26.0, 6.0, -VERTEX.z);
	c *= mix(1.0, (0.80 + 0.40 * raye) * mix(0.82, 1.12, tache), 0.35 + 0.65 * pres);
	c *= mix(1.0, 0.45 + 0.55 * mt.r, 0.8);
	ALBEDO = c;
	METALLIC = metal * mt.b;
	ROUGHNESS = clamp(mt.g + (0.5 - raye) * 0.35 * pres + (tache - 0.5) * 0.22, 0.14, 1.0);
	SPECULAR = 0.55;
	AO = mt.r;
	AO_LIGHT_AFFECT = 0.3;
	vec3 n = texture(relief, UV).rgb;
	n.xy += (texture(metal_n, uv).rg - 0.5) * 0.5 * pres;
	NORMAL_MAP = clamp(n, 0.0, 1.0);
	EMISSION = lueur * lueur_e * texture(lumieres, UV).rgb * feu + vec3(1.0, 0.75, 0.5) * touche * (0.05 + 0.95 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5)) * 0.9;
}
