shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
// Boule de feu de l astéroïde : elle gonfle, se déchire en filaments et s éteint.
uniform vec4 couleur : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float age = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 b = pow(abs(lp), vec3(4.0));
	b /= b.x + b.y + b.z;
	vec2 d = vec2(age * 0.03);
	float n = texture(bruit, lp.yz * 0.5 + d).r * b.x + texture(bruit, lp.xz * 0.5 - d).r * b.y + texture(bruit, lp.xy * 0.5 + d).r * b.z;
	float n2 = texture(bruit, lp.xy * 1.7 + n * 0.4).r;
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float vie = exp(-age * 0.75);
	float trou = smoothstep(0.25 + (1.0 - vie) * 0.38, 0.62 + (1.0 - vie) * 0.25, n * 0.65 + n2 * 0.35);
	vec3 c = mix(couleur.rgb, vec3(1.0, 0.85, 0.6), vie * vie);
	ALBEDO = c * (trou * 2.6 * vie + 2.2 * exp(-age * 5.0)) * smoothstep(0.0, 0.55, f);
	ALPHA = 1.0;
}
