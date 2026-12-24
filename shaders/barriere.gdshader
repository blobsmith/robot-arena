shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;
// Barrière d énergie orange : maille à six côtés, vagues qui passent, bord plus vif. force 0 = éteinte.
uniform float force = 1.0;
float hexa(vec2 p) {
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(mod(p, 1.0) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float h = 1.0 - smoothstep(0.02, 0.10, hexa(q * 7.0));
	float v = pow(0.5 + 0.5 * sin(r * 16.0 - TIME * 4.0), 3.0);
	float b = smoothstep(0.75, 1.0, r);
	float a = (0.10 + 0.5 * h * (0.35 + v) + 0.5 * b + 0.12 * v) * force * (0.9 + 0.1 * sin(TIME * 31.0));
	ALBEDO = vec3(1.0, 0.30, 0.06) * a * 1.6;
	ALPHA = step(r, 1.0);
}
