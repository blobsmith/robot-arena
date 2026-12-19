shader_type spatial;
render_mode cull_disabled;
// Toile de parachute : couleur des fuseaux (couleur de sommet), petits plis, coutures sombres, poussière dans les creux.
// UV : x = position dans le fuseau (0 à 1), y = du centre au bord.

uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 poussiere : source_color = vec3(0.45);

varying vec3 lp;

void vertex() { lp = VERTEX; }

void fragment() {
	float gros = texture(bruit, lp.xz * 0.07).r;
	float moyen = texture(bruit, lp.xz * 0.33 + 0.4).r;
	float pli = texture(bruit, vec2(UV.x * 0.55 + COLOR.a * 3.7, UV.y * 0.22)).r;
	vec3 c = COLOR.rgb * mix(0.72, 1.05, moyen);
	float couture = 1.0 - smoothstep(0.012, 0.03, min(UV.x, 1.0 - UV.x));
	float bande = 1.0 - smoothstep(0.004, 0.009, abs(fract(UV.y * 4.0) - 0.5) * 0.25);
	c *= 1.0 - 0.5 * max(couture, bande * 0.7);
	float sale = smoothstep(0.42, 0.72, gros * 0.6 + moyen * 0.4) * 0.75;
	sale = max(sale, smoothstep(0.9, 1.0, UV.y) * 0.5);
	ALBEDO = mix(c, poussiere, sale);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = COLOR.rgb * 0.12;
	vec3 n = NORMAL;
	float h = (pli * 0.10 + moyen * 0.03) * smoothstep(80.0, 20.0, -VERTEX.z);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
