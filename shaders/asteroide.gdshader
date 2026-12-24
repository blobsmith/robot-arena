shader_type spatial;
render_mode diffuse_burley;
// Roche des astéroïdes que l on frôle : texture posée en mètres (grand motif + détail de près), teinte qui change d un rocher à l autre.
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float grain;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	grain = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(0.013, 0.027, 0.019))) * 4375.85);
}
vec3 tri(sampler2D s, vec3 p, vec3 w) { return texture(s, p.zy).rgb * w.x + texture(s, p.xz).rgb * w.y + texture(s, p.xy).rgb * w.z; }
float triB(vec3 p, vec3 w) { return texture(bruit, p.zy).r * w.x + texture(bruit, p.xz).r * w.y + texture(bruit, p.xy).r * w.z; }

void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	float dist = length(VERTEX);
	float pres = smoothstep(420.0, 60.0, dist);
	vec3 a = tri(couleur, wp / 58.0, w);
	vec3 b = tri(couleur, wp / 11.0 + 0.3, w);
	float gros = triB(wp / 260.0, w);
	float moyen = triB(wp / 47.0, w);
	vec3 c = a * mix(vec3(1.0), b * 2.1, 0.55 * pres);
	c *= mix(vec3(0.62, 0.58, 0.55), vec3(0.98, 0.93, 0.86), grain) * mix(0.62, 1.18, smoothstep(0.3, 0.7, gros * 0.6 + moyen * 0.4));
	c = mix(c, c * vec3(1.05, 0.72, 0.55), smoothstep(0.55, 0.75, gros) * 0.6);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// relief : trois projections mélangées, à deux échelles
	vec3 r = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec3 p = k == 0 ? wp / 58.0 : wp / 11.0 + 0.3;
		float f = k == 0 ? 1.3 : 1.1 * pres;
		vec2 x = (texture(relief, p.zy).rg - 0.5) * f;
		vec2 y = (texture(relief, p.xz).rg - 0.5) * f;
		vec2 z = (texture(relief, p.xy).rg - 0.5) * f;
		r += vec3(0.0, -x.y, x.x) * w.x + vec3(y.x, 0.0, -y.y) * w.y + vec3(z.x, -z.y, 0.0) * w.z;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + r), 0.0)).xyz);
}
