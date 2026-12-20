shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// paroi lumineuse basse autour de la zone à tenir (VERTEX.y : -1.2 au sol, 1.2 en haut) ; alerte : elle clignote
uniform vec3 couleur : source_color = vec3(1.0, 0.55, 0.15);
uniform float alerte = 0.0;
varying float haut;
void vertex() {
	haut = VERTEX.y / 2.4 + 0.5;
}
void fragment() {
	float bas = smoothstep(0.12, 0.0, haut);
	float voile = pow(1.0 - clamp(haut, 0.0, 1.0), 2.5) * 0.30;
	float rayures = 0.6 + 0.4 * smoothstep(0.35, 0.65, abs(fract(UV.x * 40.0 + haut * 1.5 - TIME * 0.25) - 0.5) * 2.0);
	float cl = mix(1.0, 0.45 + 0.55 * step(0.5, fract(TIME * 3.0)), alerte);
	ALBEDO = couleur * (bas * 1.4 + voile * rayures) * cl;
}
