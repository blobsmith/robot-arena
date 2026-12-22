shader_type spatial;
// Rochers : la même rocaille que le sol, projetée sur les trois axes, grain fin de près, poussière claire sur le dessus.
render_mode diffuse_burley;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 teinte : source_color = vec3(0.6);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec2 relief(vec3 t) { vec2 r = t.rg * 2.0 - 1.0; return vec2(r.x, -r.y); }
void fragment() {
	vec3 n = normalize(wn);
	vec3 a = pow(abs(n), vec3(5.0));
	a /= a.x + a.y + a.z;
	vec3 p = wp / 5.0;
	vec3 c = texture(rock_c, p.zy).rgb * a.x + texture(rock_c, p.xz).rgb * a.y + texture(rock_c, p.xy).rgb * a.z;
	c = vec3(dot(c, vec3(0.3, 0.5, 0.2)));
	vec2 x = relief(texture(rock_n, p.zy).rgb) * 1.5 + relief(texture(grain_n, wp.zy * 0.7).rgb) * 0.7;
	vec2 y = relief(texture(rock_n, p.xz).rgb) * 1.5 + relief(texture(grain_n, wp.xz * 0.7).rgb) * 0.7;
	vec2 z = relief(texture(rock_n, p.xy).rgb) * 1.5 + relief(texture(grain_n, wp.xy * 0.7).rgb) * 0.7;
	n = normalize(n + vec3(0.0, x.y, x.x) * a.x + vec3(y.x, 0.0, y.y) * a.y + vec3(z.x, z.y, 0.0) * a.z);
	float dessus = smoothstep(0.55, 0.95, n.y);
	ALBEDO = mix(c * dot(teinte, vec3(0.333)) * 1.55, vec3(0.27, 0.27, 0.275), dessus * 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.94;
	SPECULAR = 0.25;
}
