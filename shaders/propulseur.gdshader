shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
// bouffée de gaz d un petit propulseur : cône de vapeur flou, dense à la tuyère, qui s efface en s étalant
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float force = 0.0;
varying float v;
void vertex() {
	v = clamp(-VERTEX.y, 0.0, 1.0);
	float r = mix(0.35, 3.6, pow(v, 0.8));
	float L = 15.0 * (0.55 + 0.45 * force);
	VERTEX = vec3(NORMAL.x * r, -v * L, NORMAL.z * r);
}
void fragment() {
	float f = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 1.6);
	float n = texture(bruit, vec2(UV.x * 2.0, v * 0.5 - TIME * 3.0)).r;
	ALBEDO = vec3(0.80, 0.88, 1.0);
	ALPHA = clamp(force * f * pow(max(1.0 - v, 0.0), 1.8) * (0.35 + 0.9 * n) * 1.1, 0.0, 1.0);
}
