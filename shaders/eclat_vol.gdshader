shader_type spatial;
// Éclats du combat spatial, face caméra. INSTANCE_CUSTOM : x = genre (0 halo, 1 éclair en étoile, 2 onde de choc), y = force, z = hasard, w = avancée 0 à 1
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D bruit : repeat_enable, filter_linear;
varying flat vec4 e;
varying flat vec3 teinte;

void vertex() {
	e = INSTANCE_CUSTOM;
	teinte = COLOR.rgb;
	float t = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xyz -= normalize(c.xyz) * min(t * 0.25, 3.0);      // un peu vers la caméra : la lumière déborde devant la tôle
	c.xy += VERTEX.xy * t;
	VERTEX = c.xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float bord = smoothstep(1.0, 0.7, d);
	float v;
	float blanc;
	if (e.x < 0.5) {
		v = pow(max(0.0, 1.0 - d), 3.0) * 1.3;
		blanc = smoothstep(0.30, 0.0, d) * 2.5;
	} else if (e.x < 1.5) {
		float n = texture(bruit, vec2(a / 6.283 + e.z, e.z * 3.0)).r;
		float pic = 0.25 + 0.55 * pow(abs(cos(a * 2.0 + e.z * 20.0)), 14.0) + 0.7 * max(n - 0.45, 0.0);
		float k = clamp(1.0 - d / max(pic, 0.1), 0.0, 1.0);
		v = k * k * 3.0 + pow(max(0.0, 1.0 - d), 4.0) * 1.2;
		blanc = smoothstep(0.35, 0.9, k) * 5.0;
	} else {
		float n = texture(bruit, vec2(a / 6.283 * 2.0, e.z)).r;
		float r = 0.92 * (0.95 + 0.06 * n);
		v = pow(smoothstep(0.34, 0.0, abs(d - r)), 2.0) * step(d, r) * (0.10 + 0.45 * n) + smoothstep(0.022, 0.0, abs(d - r)) * (0.3 + 1.1 * n);
		blanc = 0.0;
	}
	ALBEDO = (teinte * v + mix(teinte, vec3(1.0), 0.85) * blanc) * e.y * bord;
}
