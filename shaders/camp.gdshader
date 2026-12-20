shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// couleur du camp posée sur le robot : teinte la matière et éclaire le contour, pour le reconnaître de loin
uniform vec3 couleur : source_color = vec3(0.1, 1.0, 0.3);
uniform float teinte = 0.2;
void fragment() {
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = couleur * 0.45;
	EMISSION = couleur * bord * 0.6;
	ROUGHNESS = 0.5;
	ALPHA = clamp(teinte + bord * 0.55, 0.0, 1.0);
}
