shader_type spatial;
// Bulle de bouclier : invisible au repos, s allume quand elle arrête un tir (onde au point d impact).
// strength = bouclier restant (0..1) : plus il baisse, plus la bulle est pâle.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

instance uniform float strength = 1.0;
instance uniform float flash = 0.0;
instance uniform vec3 hit = vec3(0.0, 0.0, 0.5);
instance uniform float hit_t = 1.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	// alvéoles : lignes fines de la grille UV
	vec2 g = fract(UV * vec2(28.0, 14.0));
	float grid = max(smoothstep(0.9, 0.97, g.x), smoothstep(0.88, 0.96, g.y));
	// onde qui part du point d impact
	float d = distance(normalize(lp), normalize(hit));
	float age = clamp(hit_t, 0.0, 1.0);
	float spot = smoothstep(0.55, 0.0, d) * (1.0 - age) * 1.6;
	float wave = smoothstep(0.1, 0.0, abs(d - age * 1.4)) * (1.0 - age);
	float a = (fres * 0.9 + grid * 0.25 + 0.06) * flash + (spot + wave) * (0.4 + 0.6 * grid + fres);
	a *= mix(0.18, 1.0, strength);
	ALBEDO = vec3(0.3, 0.65, 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
}
