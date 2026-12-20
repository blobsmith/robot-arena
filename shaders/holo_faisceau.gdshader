shader_type spatial;
// Faisceau du projecteur : plus vif en bas, effacé en haut et sur les bords.
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(0.45, 0.79, 1.0);
uniform float force = 1.0;
void fragment() {
	float bord = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	ALBEDO = col * force * 0.30 * bord * pow(clamp(UV.y * 2.0, 0.0, 1.0), 1.6);
}
