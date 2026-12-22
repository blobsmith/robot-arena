shader_type spatial;
// Vitrage doré : verre sombre qui reflète un ciel noir et un sol clair, traces de poussière dans le bas, légère lueur de cabine.
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 lp;
varying vec3 ln;
varying vec3 wn;
varying vec3 wp;
void vertex() {
	lp = VERTEX;
	ln = abs(NORMAL);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = ln.x > ln.z ? lp.zy : lp.xy;
	float gros = texture(bruit, p * 0.11).r;
	float fin = texture(bruit, p * 0.9 + 0.3).r;
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, normalize(wn));
	r.y += (gros - 0.5) * 0.35;
	float horizon = smoothstep(0.12, -0.06, r.y) * mix(1.0, 0.45, smoothstep(-0.05, -0.8, r.y));      // le sol éclairé, dans la vitre
	float f = 0.25 + 0.75 * pow(1.0 - clamp(abs(dot(v, normalize(wn))), 0.0, 1.0), 3.0);
	float barre = smoothstep(0.42, 0.5, fract((p.x + p.y * 0.55) * 0.22 + gros * 0.2)) * smoothstep(0.75, 0.6, fract((p.x + p.y * 0.55) * 0.22 + gros * 0.2));
	float sale = smoothstep(0.45, 0.8, gros * 0.5 + fin * 0.5) * 0.4;
	vec3 fond = mix(vec3(0.05, 0.022, 0.004), vec3(0.2, 0.09, 0.012), gros);
	ALBEDO = mix(fond, vec3(0.42, 0.36, 0.3), sale * 0.5);
	METALLIC = 0.6 * (1.0 - sale);
	ROUGHNESS = mix(0.07, 0.6, sale);
	EMISSION = vec3(1.0, 0.56, 0.16) * (horizon * f * 0.75 + barre * 0.07 + 0.035) * (1.0 - sale * 0.6);
}
