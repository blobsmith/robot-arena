shader_type spatial;
// Sol lunaire : poussière sur le plat, rocaille par plaques et sur les pentes (textures de assets/sols/lune).
render_mode diffuse_burley;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D dust_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dust_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dust_m = 17.0;    // mètres couverts par une répétition
uniform float rock_m = 11.0;
uniform float gain = 1.3;       // clarté
uniform float dust_gain = 0.74; // poussière ramenée près de la teinte de la rocaille
uniform float bleu = 0.35;      // part gardée de la teinte bleutée des images (0 = gris neutre)
uniform vec2 lake_c;
uniform float lake_r;
uniform float lake_y;

const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // rocaille tournée de 37° : les deux quadrillages ne s'alignent pas

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// relief (convention OpenGL) ramené dans le repère de l'image : x vers la droite, y vers le bas
vec2 relief(vec3 t) {
	vec2 r = t.rg * 2.0 - 1.0;
	return vec2(r.x, -r.y);
}

void fragment() {
	vec3 n = normalize(wn);
	float n1 = texture(detail, wp.xz * 0.012).r;
	float n2 = texture(detail, wp.xz * 0.09).r;
	bool wall = n.y < 0.62;                 // pente raide : image projetée de côté, sinon elle s'étire
	bool sx = abs(n.x) > abs(n.z);
	vec2 duv = wp.xz / dust_m;
	vec2 ruv = wall ? vec2(sx ? wp.z : wp.x, -wp.y) / rock_m : TURN * wp.xz / rock_m;
	float rocky = clamp(smoothstep(0.34, 0.62, n2 * 0.45 + n1 * 0.55) + smoothstep(0.08, 0.26, 1.0 - n.y), 0.0, 1.0);

	vec3 dc = texture(dust_c, duv).rgb * dust_gain;
	vec3 rc = texture(rock_c, ruv).rgb;
	// la poussière remplit d'abord les creux (sombres) de la rocaille
	rocky = smoothstep(0.05, 0.95, rocky + (dot(rc, vec3(0.333)) - 0.2) * 1.5 * (1.0 - abs(rocky * 2.0 - 1.0)));
	vec3 c = mix(dc, rc, rocky) * gain * (0.75 + 0.5 * n1);
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, bleu);

	// givre autour du lac gelé
	float d = length(wp.xz - lake_c) / lake_r;
	float frost = (1.0 - smoothstep(0.98, 1.2 + n2 * 0.45, d)) * smoothstep(0.55, 0.85, n.y) * smoothstep(0.1, 0.3, rc.g) * 0.8;
	ALBEDO = mix(c, vec3(0.8, 0.82, 0.85), frost);

	vec2 dr = relief(texture(dust_n, duv).rgb);
	vec2 rr = relief(texture(rock_n, ruv).rgb);
	vec3 t = vec3(dr.x, 0.0, dr.y) * (1.0 - rocky);
	if (wall) {
		t += (sx ? vec3(0.0, -rr.y, rr.x) : vec3(rr.x, -rr.y, 0.0)) * rocky;
	} else {
		vec2 w = rr * TURN;                 // rotation inverse
		t += vec3(w.x, 0.0, w.y) * rocky * 1.2;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + t), 0.0)).xyz);
	ROUGHNESS = mix(0.97, 0.6, frost);
	SPECULAR = 0.2;
}
