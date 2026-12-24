shader_type spatial;
render_mode unshaded;
// Écran de pupitre : lignes de texte, courbes et voyants, différents d un écran à l autre.
varying vec3 p;
varying vec3 n;
float h(vec2 q) { return fract(sin(dot(mod(q, 811.0), vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), normalize(n) + vec3(0.0001, 0.0, 0.0)));
	vec2 q = vec2(dot(p, t), p.y);
	float ec = floor(q.x / 0.8);
	vec2 c = vec2(q.x * 34.0, q.y * 30.0);
	float l = floor(c.y);
	float fx = clamp(1.0 - length(fwidth(c)) * 0.8, 0.0, 1.0);
	float g = h(vec2(ec, 3.0));
	float texte = step(0.35, fract(c.y)) * step(0.28, h(vec2(floor(c.x), l + ec * 7.0 + floor(TIME * 0.7 + g * 9.0) * step(0.85, h(vec2(l, ec)))))) * step(0.25, h(vec2(floor(q.x * 5.0), l)));
	float courbe = smoothstep(0.012, 0.0, abs(fract(q.y * 2.2) - 0.5 - 0.22 * sin(q.x * 14.0 + TIME * (0.6 + g)) * sin(q.x * 5.0 + g * 9.0)));
	float k = mix(0.3, g > 0.5 ? texte : max(courbe, step(0.93, fract(q.x * 8.0)) * 0.2), fx);
	vec3 col = h(vec2(ec, 8.0)) > 0.8 ? vec3(1.0, 0.45, 0.12) : vec3(0.22, 0.72, 1.0);
	ALBEDO = col * (0.05 + 0.85 * k);
}
