shader_type spatial;
render_mode diffuse_burley;
// Roche de la base ennemie : texture posée en mètres sur les trois axes, creux assombris (couleur des points),
// strates, poussière sur les sols, et de fines veines de minerai chaud par endroits.
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float chaleur = 1.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = VERTEX;
	wn = normalize(NORMAL);
}
vec3 tri(sampler2D s, vec3 p, vec3 w) { return texture(s, p.zy).rgb * w.x + texture(s, p.xz).rgb * w.y + texture(s, p.xy).rgb * w.z; }
float triB(vec3 p, vec3 w) { return texture(bruit, p.zy).r * w.x + texture(bruit, p.xz).r * w.y + texture(bruit, p.xy).r * w.z; }

void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float dist = length(VERTEX);
	float pres = smoothstep(70.0, 12.0, dist);
	vec3 a = tri(couleur, wp / 13.0, w);
	vec3 b = tri(couleur, wp / 3.1 + 0.3, w);
	float gros = triB(wp / 90.0, w);
	float moyen = triB(wp / 17.0 + 0.4, w);
	vec3 c = a * mix(vec3(1.0), b * 2.2, 0.6 * pres);
	c *= mix(vec3(0.60, 0.57, 0.56), vec3(1.02, 0.94, 0.86), smoothstep(0.3, 0.7, gros * 0.55 + moyen * 0.45));
	c = mix(c, c * vec3(1.15, 0.74, 0.52), smoothstep(0.52, 0.72, gros) * 0.55);      // rouille du minerai
	float strate = texture(bruit, vec2(wp.y / 7.0 + gros * 0.8, (wp.x + wp.z) / 160.0)).r;
	c *= mix(1.0, mix(0.62, 1.22, smoothstep(0.35, 0.65, strate)), 1.0 - w.y);
	float sol = smoothstep(0.72, 0.95, n.y);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.98, 0.93, 0.88) * 0.95, sol * 0.6);
	float creux = COLOR.r;
	c *= mix(0.30, 1.0, creux);
	ALBEDO = c;
	AO = mix(0.25, 1.0, creux);
	AO_LIGHT_AFFECT = 0.35;
	// veines : fines, rares, plus nombreuses là où la roche est rouille
	float v = triB(wp / 9.0 + 0.7, w);
	float fil = pow(1.0 - clamp(abs(v - 0.5) * 9.0, 0.0, 1.0), 6.0) * smoothstep(0.63, 0.75, gros) * smoothstep(0.50, 0.64, moyen) * (1.0 - sol);
	EMISSION = vec3(1.0, 0.26, 0.05) * fil * 0.9 * chaleur;
	ROUGHNESS = mix(0.95, 0.78, moyen);
	SPECULAR = 0.22;
	vec3 r = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec3 p = k == 0 ? wp / 13.0 : wp / 3.1 + 0.3;
		float f = k == 0 ? 1.7 : 1.3 * pres;
		vec2 x = (texture(relief, p.zy).rg - 0.5) * f;
		vec2 y = (texture(relief, p.xz).rg - 0.5) * f;
		vec2 z = (texture(relief, p.xy).rg - 0.5) * f;
		r += vec3(0.0, -x.y, x.x) * w.x + vec3(y.x, 0.0, -y.y) * w.y + vec3(z.x, -z.y, 0.0) * w.z;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + r), 0.0)).xyz);
}
