shader_type spatial;
render_mode unshaded, cull_disabled;
// Cœur du réacteur : veines de plasma qui montent ; presque éteint quand force est faible.
uniform float force = 0.0;
uniform float temps = 0.0;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
void vertex() { VERTEX.xz *= 1.0 + 0.10 * force * sin(VERTEX.y * 1.7 - temps * 5.0) * sin(VERTEX.y * 0.6 + temps * 2.3); }
void fragment() {
	vec2 p = vec2(UV.x * 2.0, UV.y * 2.4);
	float a = texture(bruit, p * vec2(1.0, 0.5) + vec2(temps * 0.04, temps * 0.32)).r;
	float b = texture(bruit, p * vec2(2.0, 1.1) + vec2(-temps * 0.07, temps * 0.55) + a * 0.25).r;
	float v = pow(1.0 - abs(b * 2.0 - 1.0), 7.0);
	float bord = pow(1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0), 1.5);
	vec3 c = mix(vec3(0.16, 0.20, 0.95), vec3(0.62, 0.52, 1.0), a);
	ALBEDO = (c * (0.25 + 0.9 * a + bord) + vec3(0.55, 0.62, 1.0) * v * 1.8) * (0.05 + force * 1.25);
}
