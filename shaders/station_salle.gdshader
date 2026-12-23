shader_type spatial;
render_mode cull_disabled;
// Murs et planchers intérieurs vus à travers les baies : panneaux, portes, rampes, écrans ; éclairés d eux mêmes.
uniform float force = 1.0;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
float hash(vec2 p) { return fract(sin(dot(mod(p, 977.0), vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV;
	float px = max(length(fwidth(p)) * 0.7, 0.001);
	vec2 t = vec2(6.0, 4.0);
	vec2 id = floor(p / t);
	vec2 q = fract(p / t) * t;
	float h1 = hash(id + 2.0);
	float h2 = hash(id + 13.0);
	vec2 d = min(q, t - q);
	float j = (1.0 - smoothstep(0.06, 0.06 + px, min(d.x, d.y))) * clamp(0.2 / px, 0.0, 1.0);
	vec3 ton = mix(vec3(1.0, 0.74, 0.48), vec3(0.72, 0.88, 1.0), step(0.5, hash(floor(p / vec2(24.0, 40.0)) + 5.0)));
	vec3 base = vec3(0.30, 0.31, 0.33) * (0.6 + 0.6 * h1);
	vec3 e = base * ton * (0.13 + 0.16 * texture(bruit, p * 0.03).r);
	float rampe = step(0.55, h2) * (1.0 - smoothstep(0.10, 0.10 + px, abs(q.y - 3.3))) * step(0.7, d.x) * clamp(0.3 / px, 0.0, 1.0);
	e += ton * rampe * 2.2;
	vec2 a = (q - vec2(1.4, 1.1)) / vec2(3.0, 1.5);
	float ec = step(h2, 0.22) * step(0.0, a.x) * step(a.x, 1.0) * step(0.0, a.y) * step(a.y, 1.0);
	float l = step(0.4, fract(a.y * 8.0)) * step(a.x, 0.3 + 0.7 * hash(vec2(floor(a.y * 8.0), h1 * 80.0)));
	e = mix(e, (h1 > 0.75 ? vec3(1.0, 0.45, 0.14) : vec3(0.20, 0.72, 1.0)) * (0.2 + 0.7 * mix(l, 0.5, smoothstep(0.1, 0.4, px))), ec);
	ALBEDO = base * (1.0 - 0.7 * j);
	ROUGHNESS = 0.5;
	METALLIC = 0.2;
	EMISSION = e * force * (1.0 - j);
}
