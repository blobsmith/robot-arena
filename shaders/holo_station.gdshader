shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_opaque, shadows_disabled;
// Maquette de la station en lumière : contours vifs, lignes qui défilent.
uniform vec3 col : source_color = vec3(0.16, 0.58, 1.0);
varying float y;
void vertex() { y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	float f = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 1.6);
	float l = 0.75 + 0.25 * sin(y * 160.0 - TIME * 4.0);
	float b = smoothstep(0.05, 0.0, abs(fract(y * 0.35 - TIME * 0.12) - 0.5));
	ALBEDO = col * (0.02 + 0.30 * f + 0.25 * b) * l;
}
