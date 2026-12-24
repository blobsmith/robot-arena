shader_type spatial;
// Traînée de missile : fumée claire, brûlante tout près du moteur, qui se troue et s efface. COLOR.a = âge (0 à 1), UV.x = -1 à 1 en travers
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
void fragment() {
	float u = COLOR.a;
	float n = texture(bruit, vec2(UV.x * 0.20, UV.y * 0.33)).r * 0.6 + texture(bruit, vec2(UV.x * 0.5 + 0.3, UV.y * 1.1)).r * 0.4;
	float bord = 1.0 - abs(UV.x);
	float a = smoothstep(0.0, 0.75, bord + (n - 0.5) * 0.9 * u) * pow(1.0 - u, 1.5);
	a *= mix(1.0, smoothstep(0.25, 0.75, n), u);
	float chaud = smoothstep(0.14, 0.0, u);
	ALBEDO = mix(vec3(0.42, 0.43, 0.46) * (0.7 + 0.5 * n), vec3(3.4, 1.5, 0.5), chaud);
	ALPHA = clamp(a * 0.55 + chaud * bord * 0.6, 0.0, 1.0);
}
