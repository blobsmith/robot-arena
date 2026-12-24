shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Le rouge diffus autour de l œil : il remplit la visière et s éteint doucement.
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p * vec2(1.0, 1.15));
	float a = exp(-r * r * 9.0) * smoothstep(1.0, 0.55, r);
	ALBEDO = vec3(0.72, 0.030, 0.018) * a * smoothstep(0.05, 0.6, abs(dot(NORMAL, VIEW)));
}
