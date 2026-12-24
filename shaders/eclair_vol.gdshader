shader_type spatial;
// Arc électrique : filament blanc très fin au milieu d une lueur rouge diffuse. UV.x : -1 à 1 en travers, UV.y : 0 à 1 le long
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
void fragment() {
	float d = abs(UV.x);
	float bout = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.94, UV.y);
	float lueur = pow(max(1.0 - d, 0.0), 3.0);
	float fil = smoothstep(0.10, 0.02, d);
	ALBEDO = (vec3(1.0, 0.07, 0.025) * lueur * 0.9 + vec3(3.4, 2.0, 1.7) * fil * (0.4 + 0.6 * bout)) * COLOR.r;
}
