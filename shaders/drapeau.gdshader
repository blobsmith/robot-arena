shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// toile de drapeau : ondule de plus en plus vers le bord libre ; bande claire et chevron
uniform vec3 couleur : source_color = vec3(0.3, 0.6, 1.0);
void vertex() {
	float k = UV.x;
	VERTEX.z += (sin(k * 7.0 - TIME * 4.2) * 0.13 + sin(k * 13.0 - TIME * 6.1 + UV.y * 3.0) * 0.04) * k;
	VERTEX.y += sin(k * 5.0 - TIME * 3.0) * 0.04 * k;
}
void fragment() {
	float v = abs(UV.y - 0.5);
	float chevron = smoothstep(0.07, 0.05, abs(UV.x - 0.42 + v * 0.55));
	float bord = step(0.45, v);
	vec3 c = mix(couleur * 0.75, vec3(0.95), max(chevron, bord * 0.7));
	float pli = 0.8 + 0.25 * sin(UV.x * 7.0 - TIME * 4.2 + 1.3);
	ALBEDO = c * pli;
	EMISSION = c * pli * 0.55;
	ROUGHNESS = 0.8;
}
