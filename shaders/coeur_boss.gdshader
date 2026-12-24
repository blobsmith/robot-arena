shader_type spatial;
render_mode unshaded;
// Le cœur du boss : une boule de braise, blanche au milieu, rouge sombre au bord, avec des cellules qui bougent.
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float n = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 p = lp.xy * 0.42;
	float a = texture(bruit, p + vec2(TIME * 0.03, 0.0)).r;
	float b = texture(bruit, p * 1.9 - vec2(0.0, TIME * 0.05) + a * 0.2).r;
	float cel = 1.0 - smoothstep(0.0, 0.10, abs(b - 0.5));
	vec3 c = mix(vec3(0.16, 0.003, 0.001), vec3(0.95, 0.030, 0.012), smoothstep(0.05, 0.75, n));
	c += vec3(1.6, 0.62, 0.42) * pow(n, 9.0) * 1.5 + vec3(1.0, 0.09, 0.03) * cel * 0.8 * n;
	ALBEDO = c * force * (0.65 + 0.7 * a);
}
