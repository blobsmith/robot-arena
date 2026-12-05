shader_type spatial;
// Sol martien : régolithe ocre, roche sombre striée sur les pentes, poussière claire, givre autour du lac.
render_mode diffuse_burley;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec2 lake_c;
uniform float lake_r;
uniform float lake_y;
uniform vec2 red_c = vec2(20.0, -130.0);   // cratère rouge : sol plus rouge (oxyde de fer)
uniform float red_r = 30.0;
uniform vec2 mine_c = vec2(-10.0, 140.0);  // mine de fer : sol sombre, minerai

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(detail, wp.xz * 0.012).r;
	float n2 = texture(detail, wp.xz * 0.09).r;
	float n3 = texture(detail, wp.xz * 0.6).r;
	float n4 = texture(detail, wp.xz * 2.7).r;
	float slope = 1.0 - wn.y;
	vec3 regolith = mix(vec3(0.50, 0.24, 0.12), vec3(0.70, 0.40, 0.21), smoothstep(0.25, 0.75, n1));
	regolith = mix(regolith, vec3(0.36, 0.20, 0.13), smoothstep(0.62, 0.8, n2) * 0.5);   // plaques de basalte
	regolith *= 0.82 + 0.32 * n3;
	// roche des pentes : couches horizontales (strates)
	float strata = 0.5 + 0.5 * sin(wp.y * 2.4 + n2 * 4.0);
	vec3 rock = mix(vec3(0.25, 0.15, 0.10), vec3(0.47, 0.28, 0.17), n2) * (0.75 + 0.4 * strata);
	float r = smoothstep(0.22, 0.42, slope + (n3 - 0.5) * 0.18);
	vec3 c = mix(regolith, rock, r);
	float rd = length(wp.xz - red_c) / red_r;
	float red = (1.0 - smoothstep(0.9, 1.5, rd + (n2 - 0.5) * 0.4));
	c = mix(c, c * vec3(1.25, 0.62, 0.5) + vec3(0.06, 0.0, 0.0), red * 0.85);
	float md = length(wp.xz - mine_c) / 24.0;
	float ore = (1.0 - smoothstep(0.7, 1.2, md + (n3 - 0.5) * 0.5));
	c = mix(c, vec3(0.22, 0.12, 0.09) * (0.8 + 0.5 * n4), ore * 0.75);
	// givre et neige carbonique autour du lac gelé (moins sur les pentes)
	float d = length(wp.xz - lake_c) / lake_r;
	float frost = (1.0 - smoothstep(0.98, 1.2 + n2 * 0.45, d)) * smoothstep(0.55, 0.85, wn.y + (n3 - 0.5) * 0.5);
	frost *= smoothstep(0.45, 0.7, n4 * 0.5 + n3 * 0.7) * 0.85;
	c = mix(c, vec3(0.86, 0.87, 0.9), frost);
	ALBEDO = c * (0.88 + 0.24 * n4);
	ROUGHNESS = mix(0.96, 0.55, frost);
	SPECULAR = 0.3;
}
