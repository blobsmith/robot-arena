shader_type spatial;
// Constructions martiennes : cadre en poutres de métal + panneaux de régolithe compacté au milieu.

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
instance uniform vec3 size = vec3(4.0, 3.0, 0.3);
instance uniform float shade = 1.0;      // s'assombrit quand la pièce est abîmée
instance uniform float pyramid = 0.0;    // 1 = toit en pyramide

varying vec3 lp;
varying vec3 ln;
varying vec3 wp;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 an = abs(ln);
	float e;
	vec2 uv;
	if (pyramid > 0.5) {
		e = min(min(abs(lp.x), abs(lp.z)) * 0.75, (lp.y + 0.8) * 1.4);
		uv = lp.xz + lp.y;
	} else {
		vec3 d = size * 0.5 - abs(lp);
		if (an.x > 0.5) { d.x = 1e3; uv = lp.zy; }
		else if (an.y > 0.5) { d.y = 1e3; uv = lp.xz; }
		else { d.z = 1e3; uv = lp.xy; }
		e = min(d.x, min(d.y, d.z));
		// traverse au milieu des grands panneaux
		if (size.y > 2.0 && an.y < 0.5) e = min(e, abs(lp.y) + 0.06);
	}
	float frame = 1.0 - smoothstep(0.2, 0.22, e);
	float n = texture(detail, uv * 0.35 + wp.y * 0.05).r;
	float n2 = texture(detail, uv * 1.7).r;
	// panneaux : blocs de régolithe compacté, joints plus sombres
	vec2 g = abs(fract(uv / vec2(1.0, 0.75)) - 0.5);
	float seam = smoothstep(0.47, 0.49, max(g.x, g.y));
	vec3 panel = mix(vec3(0.52, 0.27, 0.14), vec3(0.70, 0.42, 0.23), n) * (0.85 + 0.3 * n2);
	panel *= 1.0 - seam * 0.35;
	// métal : gris brossé, rivets, poussière ocre
	vec3 metal = vec3(0.40, 0.41, 0.43) * (0.8 + 0.35 * n2);
	metal = mix(metal, vec3(0.6, 0.4, 0.27), smoothstep(0.6, 0.85, n) * 0.5);
	vec2 rv = fract(uv * 2.0) - 0.5;
	float rivet = (1.0 - smoothstep(0.06, 0.09, length(rv))) * step(0.06, e) * frame;
	metal *= 1.0 + rivet * 0.6;
	vec3 c = mix(panel, metal, frame);
	ALBEDO = c * shade;
	METALLIC = frame * 0.8;
	ROUGHNESS = mix(0.93, 0.4 + 0.2 * n2, frame);
}
