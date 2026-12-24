shader_type spatial;
// Feu et fumée des épaves dans l espace : bouffées déchirées par le bruit, brûlantes au cœur, puis noires. Particules (COLOR = teinte selon l âge).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
varying flat vec2 graine;
varying flat float age;
void vertex() {
	float a = INSTANCE_CUSTOM.x;
	age = INSTANCE_CUSTOM.y;
	graine = vec2(fract(a * 3.71), fract(a * 7.13));
	float t = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	c.xy += r * VERTEX.xy * t;
	VERTEX = c.xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(bruit, UV * 0.34 + graine + vec2(0.0, age * 0.10)).r;
	float f = texture(bruit, UV * 1.1 + graine.yx - vec2(age * 0.16, 0.0)).r;
	float m = n * 0.62 + f * 0.38;
	float corps = 1.0 - length(p + (vec2(n, f) - 0.5) * 0.5);
	float v = smoothstep(0.02, 0.42, corps - (1.0 - m) * (0.55 + 0.5 * age) + 0.22);
	float chaud = clamp(1.0 - age * 1.7, 0.0, 1.0);
	vec3 feu = mix(vec3(0.75, 0.05, 0.008), vec3(1.9, 0.75, 0.20), smoothstep(0.35, 0.95, v * (0.5 + m)));
	ALBEDO = mix(COLOR.rgb * (0.4 + 0.9 * m), feu * (0.5 + 1.1 * m), chaud);
	ALPHA = clamp(v * COLOR.a * 0.9, 0.0, 1.0);
}
