shader_type spatial;
// Dôme de protection d un module de départ : toujours visible tant qu il tient,
// plus pâle quand il faiblit, onde au point d impact quand il arrête un tir. Visible aussi de l intérieur.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float strength = 1.0;
instance uniform float flash = 0.0;
instance uniform vec3 hit = vec3(0.0, 1.0, 0.0);
instance uniform float hit_t = 1.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	// alvéoles hexagonales approchées : grille décalée
	vec2 uv = UV * vec2(64.0, 26.0);
	uv.x += step(1.0, mod(floor(uv.y), 2.0)) * 0.5;
	vec2 g = abs(fract(uv) - 0.5);
	float cell = smoothstep(0.40, 0.48, max(g.x, g.y));
	float d = distance(normalize(lp), normalize(hit));
	float age = clamp(hit_t, 0.0, 1.0);
	float spot = smoothstep(0.3, 0.0, d) * (1.0 - age) * 3.0;
	float wave = smoothstep(0.08, 0.0, abs(d - age * 1.2)) * (1.0 - age);
	float base = (fres * 0.45 + cell * 0.07 + 0.015) * (0.25 + 0.75 * strength);
	float a = base * (1.0 + flash) + (spot + wave) * (0.35 + cell * 1.5);
	// le bas de la sphère est sous le sol : on l efface en douceur
	a *= smoothstep(-0.15, 0.05, lp.y);
	ALBEDO = vec3(0.3, 0.65, 1.0);
	ALPHA = clamp(a * step(0.001, strength + flash), 0.0, 1.0);
}
