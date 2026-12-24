shader_type spatial;
render_mode unshaded;
// L œil du boss : une braise ronde et floue, claire au centre, rouge profond au bord. Aucun motif, rien que du dégradé.
void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = sqrt(1.0 - nv * nv);
	vec3 c = mix(vec3(0.80, 0.030, 0.018), vec3(0.20, 0.006, 0.005), smoothstep(0.35, 1.0, r));
	c += vec3(1.0, 0.16, 0.07) * exp(-r * r * 7.0) * 0.8 + vec3(1.0, 0.72, 0.48) * exp(-r * r * 26.0) * 1.3;
	ALBEDO = c * (0.96 + 0.04 * sin(TIME * 3.0));
}
