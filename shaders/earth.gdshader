shader_type spatial;
render_mode unshaded;
// La Terre au loin : continents, nuages, reflet du soleil sur la mer et bord bleuté de l air.

uniform vec3 light_dir = vec3(0.84, 0.41, 0.36);
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 c = texture(couleur, UV).rgb;
	vec3 s = normalize((VIEW_MATRIX * vec4(light_dir, 0.0)).xyz);
	float l = dot(NORMAL, s);
	float bord = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float jour = smoothstep(-0.08, 0.35, l);
	float mer = smoothstep(0.05, 0.2, c.b - c.r) * (1.0 - smoothstep(0.2, 0.5, c.r));
	c += vec3(1.0, 0.95, 0.85) * pow(max(dot(NORMAL, normalize(s + VIEW)), 0.0), 60.0) * mer * 0.8;
	c = mix(c, vec3(0.25, 0.5, 1.0), pow(bord, 2.5) * 0.75);
	ALBEDO = c * jour * 1.9 * max(l + 0.15, 0.0) + vec3(0.1, 0.3, 1.0) * pow(bord, 4.0) * jour * 1.4;
}
