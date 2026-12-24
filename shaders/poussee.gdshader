shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
// flamme d un réacteur de chasseur : cône qui s allonge avec la poussée, cœur blanc et anneaux de choc
// maillage : Endgame._jet_mesh (y de 0 à -1, normale = direction du rayon)
uniform vec3 couleur : source_color = vec3(0.3, 0.6, 1.0);
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float r0 = 0.62;
instance uniform float force = 0.5;      // 0 ralenti, 1 plein gaz, 1,6 accélération
varying float v;
void vertex() {
	v = clamp(-VERTEX.y, 0.0, 1.0);
	float r = r0 * mix(1.0, 0.12, pow(v, 0.7)) * (0.85 + 0.15 * force);
	VERTEX = vec3(NORMAL.x * r, -v * (1.2 + 5.2 * force), NORMAL.z * r);
}
void fragment() {
	float f = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 1.4);
	float n = texture(bruit, vec2(UV.x * 2.0, v * 0.6 - TIME * 4.0)).r;
	float choc = 0.75 + 0.45 * pow(0.5 + 0.5 * cos(v * 34.0), 3.0) * (1.0 - v);
	float a = f * pow(1.0 - v, 1.5) * (0.55 + 0.7 * n) * choc;
	ALBEDO = mix(couleur, vec3(1.0), 0.65 * pow(1.0 - v, 5.0) * f) * (1.4 + 1.6 * force);
	ALPHA = clamp(a * (0.35 + 0.6 * force), 0.0, 1.0);
}
