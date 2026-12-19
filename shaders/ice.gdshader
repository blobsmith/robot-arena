shader_type spatial;
// Glace du lac : bleu profond translucide et zones blanches, fissures, poussière ocre déposée par le vent.

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D cells : filter_linear_mipmap, repeat_enable;

uniform vec3 dust_col = vec3(0.72, 0.5, 0.34);   // poussière du sol (ocre sur Mars, grise sur la Lune)

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(detail, wp.xz * 0.03).r;
	float n2 = texture(detail, wp.xz * 0.21).r;
	float c1 = texture(cells, wp.xz * 0.025).r;
	float c2 = texture(cells, wp.xz * 0.09 + 0.37).r;
	float crack = (1.0 - smoothstep(0.0, 0.035, c1)) + 0.6 * (1.0 - smoothstep(0.0, 0.025, c2));
	vec3 deep = vec3(0.16, 0.36, 0.48);
	vec3 white = vec3(0.80, 0.87, 0.92);
	vec3 col = mix(deep, white, smoothstep(0.35, 0.8, n + (n2 - 0.5) * 0.4));
	float dust = smoothstep(0.62, 0.85, n2) * 0.45;
	col = mix(col, dust_col, dust);
	col = mix(col, vec3(0.95, 0.97, 1.0), clamp(crack, 0.0, 1.0) * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.05, 0.45, max(dust * 1.6, smoothstep(0.5, 0.9, n)));
	SPECULAR = 0.7;
	RIM = 0.25;
	// légère irrégularité de la surface pour que les reflets bougent
	NORMAL_MAP = normalize(vec3(0.5 + (n2 - 0.5) * 0.25, 0.5 + (n - 0.5) * 0.25, 1.0));
}
