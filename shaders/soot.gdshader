shader_type spatial;
render_mode blend_mix, depth_draw_never;
// Salissures posées par-dessus la navette : suie qui remonte depuis les réacteurs, coulures, taches et rayures.

uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float suie = 0.45;         // monte au décollage
varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX;
	n = abs(NORMAL);
}

void fragment() {
	vec2 q = n.x > n.z ? p.zy : p.xy;
	if (n.y > 0.75) q = p.xz;
	float gros = texture(bruit, q * 0.055).r;
	float fin = texture(bruit, q * 0.31 + 0.4).r;
	float coule = texture(bruit, vec2(q.x * 0.42, q.y * 0.022) + 0.2).r;
	float trait = texture(bruit, vec2(q.x * 1.9, q.y * 0.06) + 0.7).r;
	float bas = 1.0 - smoothstep(3.0, 11.0 + 17.0 * suie, p.y + (coule - 0.5) * 22.0);
	float a = bas * (0.45 + 0.55 * suie) * smoothstep(0.2, 0.6, fin * 0.4 + gros * 0.6 + bas * 0.3);
	a = max(a, smoothstep(0.54, 0.74, coule) * 0.55 * (0.5 + suie));
	a = max(a, smoothstep(0.56, 0.72, gros * 0.65 + fin * 0.35) * 0.6);
	a = max(a, smoothstep(0.64, 0.70, trait) * 0.45);
	ALBEDO = mix(vec3(0.016, 0.014, 0.013), vec3(0.075, 0.05, 0.035), smoothstep(0.35, 0.7, fin));
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	ALPHA = clamp(a, 0.0, 0.88);
}
