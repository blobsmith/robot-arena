shader_type spatial;
// Flamme de bouche : mode 0 = étoile face caméra, mode 1 = langue de feu dans l axe du canon.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform int mode = 0;
instance uniform vec4 etat = vec4(0.0);   // force, hasard, taille, -
uniform sampler2D bruit : repeat_enable, filter_linear;

void vertex() {
	if (mode == 0) {
		vec4 c = VIEW_MATRIX * MODEL_MATRIX[3];
		float a = etat.y * 6.283;
		vec2 p = VERTEX.xy * etat.z;
		c.xy += vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
		c.z += 0.25;      // un peu vers la caméra : la flamme déborde autour de l arme
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
		VERTEX = c.xyz;
	}
}

void fragment() {
	float f = etat.x;
	float v;
	if (mode == 0) {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		float a = atan(p.y, p.x);
		float n = texture(bruit, vec2(a / 6.283, etat.y)).r;
		float pic = 0.30 + 0.45 * pow(abs(cos(a * 2.5 + etat.y * 9.0)), 7.0) + 0.45 * (n - 0.4);
		v = clamp(1.0 - d / max(pic, 0.12), 0.0, 1.0);
		v = v * v + 0.22 * pow(max(0.0, 1.0 - d), 3.0);
	} else {
		float x = UV.x;                        // 0 au canon, 1 au bout
		float y = abs(UV.y * 2.0 - 1.0);
		float n = texture(bruit, vec2(x * 0.7 - etat.y * 3.0, UV.y * 0.6 + etat.y)).r;
		float l = (0.18 + 0.85 * x) * (1.0 - x) * 1.7 * (0.55 + 0.9 * n);
		v = clamp(1.0 - y / max(l, 0.02), 0.0, 1.0) * smoothstep(1.0, 0.55, x + n * 0.25);
	}
	v *= f;
	vec3 col = mix(vec3(1.0, 0.28, 0.04), vec3(1.0, 0.72, 0.28), smoothstep(0.05, 0.35, v));
	col = mix(col, vec3(1.0, 0.96, 0.86), smoothstep(0.35, 0.8, v));
	ALBEDO = col * v * 11.0;
	ALPHA = clamp(v * 1.3, 0.0, 1.0);
}
