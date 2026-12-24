shader_type spatial;
// Cœur rouge des générateurs et fond des réacteurs : brûlant au milieu, rouge profond au bord. UV : -1 à 1 depuis l axe.
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
instance uniform float force : instance_index(2) = 1.0;      // indices distincts de ceux de croiseur.gdshader : les deux matières sont sur la même pièce
void fragment() {
	float r = length(UV);
	float a = atan(UV.y, UV.x);
	float n = texture(bruit, vec2(a * 0.32 + TIME * 0.015, r * 0.25 - TIME * 0.05)).r;
	float bat = 0.94 + 0.06 * sin(TIME * 2.3);
	float coeur = smoothstep(0.62 + 0.25 * (n - 0.5), 0.0, r);
	vec3 c = vec3(0.42, 0.008, 0.005) * (0.55 + 0.9 * n) * smoothstep(1.05, 0.55, r) + vec3(0.10, 0.002, 0.001);
	c += vec3(1.5, 0.06, 0.035) * pow(coeur, 1.3) + vec3(1.6, 0.80, 0.55) * pow(coeur, 5.0);
	c *= 1.0 - 0.35 * smoothstep(0.03, 0.0, abs(r - 0.70)) - 0.3 * smoothstep(0.02, 0.0, abs(r - 0.86));
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.25;
	EMISSION = c * 1.7 * force * bat;
}
