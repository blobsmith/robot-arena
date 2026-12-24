shader_type spatial;
render_mode unshaded, shadows_disabled;
// Minerai en fusion : croûte sombre craquelée qui dérive sur une masse orange.
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz / 26.0;
	float a = texture(bruit, p + vec2(TIME * 0.006, TIME * 0.003)).r;
	float b = texture(bruit, p * 2.7 + a * 0.35 - vec2(TIME * 0.004, -TIME * 0.007)).r;
	float fil = pow(1.0 - clamp(abs(b - 0.5) * 5.0, 0.0, 1.0), 2.5);
	float chaud = smoothstep(0.50, 0.68, a) * 0.8 + fil;
	ALBEDO = (vec3(0.05, 0.012, 0.006) + mix(vec3(0.9, 0.10, 0.01), vec3(1.0, 0.55, 0.14), clamp(chaud - 0.4, 0.0, 1.0)) * chaud * 2.2) * force;
}
