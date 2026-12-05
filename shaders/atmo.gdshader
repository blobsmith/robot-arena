shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
// fine atmosphère de Mars : halo orangé sur le bord éclairé de la planète

uniform vec3 light_dir = vec3(0.85, 0.3, -0.45);

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float l = clamp(dot(wn, normalize(light_dir)) + 0.25, 0.0, 1.0);
	ALBEDO = vec3(0.95, 0.6, 0.4) * pow(rim, 3.0) * l * 1.6;
}
