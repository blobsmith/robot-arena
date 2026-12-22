shader_type spatial;
// Blindage des robots : leurs propres textures (couleur, relief, matière, lumières), plus ce qu on voit de près :
// rayures, micro-relief du métal, crasse dans les creux, et poussière lunaire qui monte sur les jambes.
render_mode cull_back;

uniform vec4 teinte : source_color = vec4(1.0);
uniform float gain = 1.0;
uniform sampler2D couleur : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float force = 1.0;
uniform sampler2D matiere : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;   // R creux, V rugosité, B métal
uniform bool a_matiere = false;
uniform float metal = 0.3;
uniform float rugosite = 0.5;
uniform vec3 lueur : source_color = vec3(0.0);
uniform float lueur_e = 0.0;
uniform sampler2D lumieres : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float finesse = 8.0;       // répétitions des détails fins par unité de texture
uniform float usure = 1.0;
uniform float poudre = 1.0;        // poussière sur les jambes
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying float haut;
varying float dessus;

void vertex() {
	haut = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
	dessus = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec2 uv = UV * finesse;
	vec3 c = texture(couleur, UV).rgb * teinte.rgb * gain;
	vec3 mt = a_matiere ? texture(matiere, UV).rgb : vec3(1.0);
	float raye = texture(grain, uv).g;
	float tache = texture(bruit, uv * 0.31).r;
	float fin = texture(bruit, uv * 1.7 + 0.3).r;
	float m = metal * (a_matiere ? mt.b : 1.0);
	float r = rugosite * (a_matiere ? mt.g : 1.0);

	c *= (0.84 + 0.32 * raye) * mix(0.8, 1.12, tache);
	c *= mix(1.0, 0.5 + 0.5 * mt.r, 0.8);                       // crasse dans les creux
	float nu = smoothstep(0.70, 0.78, raye * 0.5 + tache * 0.5) * usure;      // éraflures jusqu au métal
	c = mix(c, vec3(0.42, 0.41, 0.40), nu * 0.55);
	m = mix(m, 0.75, nu);
	r = mix(r + (0.5 - raye) * 0.4 + (tache - 0.5) * 0.25, 0.34, nu);

	float sale = smoothstep(0.62, -0.05, haut + (tache - 0.5) * 0.9) * 0.62;
	sale = max(sale, smoothstep(0.5, 1.0, dessus) * smoothstep(0.42, 0.7, tache * 0.6 + fin * 0.4) * 0.4);
	sale *= poudre * (0.7 + 0.5 * fin);
	sale = clamp(sale, 0.0, 0.9);
	ALBEDO = mix(c, vec3(0.25, 0.248, 0.245), sale);
	METALLIC = m * (1.0 - sale);
	ROUGHNESS = clamp(mix(r, 0.95, sale), 0.12, 1.0);
	SPECULAR = 0.55;
	AO = mt.r;
	AO_LIGHT_AFFECT = 0.25;
	vec3 n = texture(relief, UV).rgb;
	n.xy = (n.xy - 0.5) * force + 0.5;
	n.xy += (texture(metal_n, uv).rg - 0.5) * 0.55 * (1.0 - sale) * smoothstep(14.0, 4.0, -VERTEX.z);
	NORMAL_MAP = clamp(n, 0.0, 1.0);
	EMISSION = lueur * lueur_e * texture(lumieres, UV).rgb;
}
