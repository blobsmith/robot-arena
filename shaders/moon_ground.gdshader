shader_type spatial;
// Sol lunaire : une seule rocaille sur tout le terrain (textures 8192 de assets/sols/lune), posée deux fois
// avec des angles différents et mélangée par plaques pour que la répétition ne se voie pas.
// Par-dessus (assets/matieres) : petits cratères de 40 cm à 14 m, puis poussière, grains et gravier vus de près.
render_mode diffuse_burley;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crat_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sol : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;   // R grains, V sol remué, B creux
uniform float rock_m = 22.0;    // mètres couverts par une répétition
uniform float gain = 1.3;       // clarté
uniform float bleu = 0.35;      // part gardée de la teinte bleutée des images (0 = gris neutre)
uniform vec2 lake_c;
uniform float lake_r;
uniform float lake_y;

const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // seconde pose tournée de 37° : les deux quadrillages ne s'alignent pas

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
	vec2 m = wall ? vec2(sx ? wp.z : wp.x, -wp.y) : wp.xz;
	vec2 p = m / rock_m;
	vec2 q = TURN * p + vec2(0.37, 0.61);

	vec3 ca = texture(rock_c, p).rgb;
	vec3 cb = texture(rock_c, q).rgb;
	// passage d'une pose à l'autre : les pierres claires (hautes) de l'une recouvrent les creux de l'autre
	float k = smoothstep(0.35, 0.65, n1 * 0.6 + n2 * 0.4 + (dot(cb - ca, vec3(0.333))) * 0.8);
	vec3 rc = mix(ca, cb, k);
	vec3 c = rc * gain * (0.75 + 0.5 * n1);
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, bleu);

	float plat = smoothstep(0.62, 0.8, n.y);
	float pres = smoothstep(55.0, 12.0, -VERTEX.z);
	vec2 u1 = wp.xz / 48.0;
	vec2 u2 = TURN * wp.xz / 131.0 + 0.23;
	vec4 s1 = texture(sol, u1);
	vec4 s2 = texture(sol, u2);
	float g = texture(sol, m / 3.0).r;
	// poussière plus claire là où le sol a été remué, plus sombre au fond des creux
	c *= mix(1.0, (0.76 + 0.48 * s1.g) * (0.84 + 0.32 * s2.g) * (0.86 + 0.28 * s1.b), plat);
	c *= mix(1.0, 0.72 + 0.56 * g, pres * 0.8);

	// givre autour du lac gelé
	float d = length(wp.xz - lake_c) / lake_r;
	float frost = (1.0 - smoothstep(0.98, 1.2 + n2 * 0.45, d)) * smoothstep(0.55, 0.85, n.y) * smoothstep(0.1, 0.3, rc.g) * 0.8;
	ALBEDO = mix(c, vec3(0.8, 0.82, 0.85), frost);

	// reliefs ajoutés ; les poses tournées sont ramenées par la rotation inverse
	vec2 w = mix(relief(texture(rock_n, p).rgb), relief(texture(rock_n, q).rgb) * TURN, k) * 1.15;
	w += (relief(texture(crat_n, u1).rgb) * 0.5 + relief(texture(crat_n, u2).rgb) * TURN * 0.3) * plat;
	w += relief(texture(grain_n, m / 3.0).rgb) * 0.5 * pres;
	vec3 t = wall ? (sx ? vec3(0.0, -w.y, w.x) : vec3(w.x, -w.y, 0.0)) : vec3(w.x, 0.0, w.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + t), 0.0)).xyz);
	ROUGHNESS = mix(0.97, 0.6, frost);
	SPECULAR = 0.2;
}
