shader_type spatial;
// Bouclier du croiseur : une pellicule d énergie collée à la coque. Presque invisible, elle s allume en alvéoles là où un tir arrive.
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec4 impacts[8];                 // xyz dans le repère du vaisseau, w = âge en secondes (négatif : éteint)
uniform float tombe = 0.0;               // 0 en place, 1 effondré
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
varying vec3 lp;
void vertex() { lp = VERTEX; VERTEX += NORMAL * 0.12; }
float hexa(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p + s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(dot(g, vec2(0.5, 0.8660254)), g.x);
}
void fragment() {
	vec2 u = vec2(lp.z, lp.x * 0.7 + lp.y) / 3.4;
	float h = hexa(u);
	float fil = smoothstep(0.07, 0.0, h);
	float n = texture(bruit, vec2(lp.z * 0.011 - TIME * 0.05, lp.y * 0.02 + lp.x * 0.012)).r;
	float rasant = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float f = 0.035 * fil * smoothstep(0.42, 0.7, n) + 0.10 * rasant * n;
	for (int i = 0; i < 8; i++) {
		float t = impacts[i].w;
		if (t < 0.0) continue;
		float d = distance(lp, impacts[i].xyz);
		float r = 5.0 + t * 46.0;
		float v = exp(-t * 3.6);
		f += v * (smoothstep(9.0, 0.0, abs(d - r)) * (0.25 + 1.3 * fil) + 1.2 * smoothstep(9.0, 0.0, d));
	}
	if (tombe > 0.0) {
		float seuil = texture(bruit, vec2(lp.z * 0.02, lp.y * 0.05 + lp.x * 0.03)).r;
		float k = smoothstep(0.0, 0.10, seuil - tombe * 0.95 + 0.05);
		f = (f + 0.9 * (0.25 + fil) * (1.0 - tombe) + 2.0 * smoothstep(0.12, 0.0, abs(seuil - tombe * 0.95))) * k;
	}
	ALBEDO = mix(vec3(1.0, 0.07, 0.03), vec3(1.0, 0.55, 0.35), clamp(f * 0.35, 0.0, 1.0)) * f;
}
