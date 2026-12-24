shader_type spatial;
// Petit propulseur vers le bas : cœur clair, bord fondu, pointe qui se perd et tremble.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform float force = 1.0;
varying float bas;      // 0 à la sortie, 1 à la pointe
varying vec3 ici;
void vertex() { bas = clamp(0.5 - VERTEX.y, 0.0, 1.0); ici = VERTEX; }
void fragment() {
	float reste = clamp(1.0 - bas, 0.0, 1.0);
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fin = pow(reste, 1.6) * (0.85 + 0.15 * sin(TIME * 47.0 + bas * 19.0));
	float coeur = pow(face, 5.0) * pow(reste, 2.5);
	ALBEDO = (vec3(0.05, 0.20, 0.85) * pow(face, 2.2) * fin * 0.55 + vec3(0.55, 0.78, 1.0) * coeur * 0.8) * force;
}
