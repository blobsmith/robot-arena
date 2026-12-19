shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, shadows_disabled, cull_disabled;
// Bouffée du nuage de décollage : disque face caméra éclairé comme une boule bosselée par le soleil,
// et de l intérieur par les flammes bleues. INSTANCE_CUSTOM : opacité, graine, chaleur, rotation. COLOR : direction depuis le cœur du nuage.

uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 soleil = vec3(0.84, 0.41, 0.36);
uniform vec3 clair : source_color = vec3(0.95, 0.94, 0.93);
uniform vec3 sombre : source_color = vec3(0.30, 0.32, 0.37);
uniform vec3 foyer = vec3(0.0);      // bas de la flamme
uniform float lueur = 0.0;
varying vec4 d;
varying vec3 dehors;
varying float taille;

void vertex() {
	d = INSTANCE_CUSTOM;
	dehors = COLOR.rgb * 2.0 - 1.0;
	taille = length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(VERTEX.xy * taille, 0.0);
}

float bosse(vec2 q, float s) {
	return textureLod(bruit, q * 0.10 + vec2(s * 7.3, s * 3.1), 2.0).r * 0.72 + texture(bruit, q * 0.27 + vec2(s * 1.7, s * 9.1)).r * 0.28;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	q.y = -q.y;
	float ca = cos(d.w);
	float sa = sin(d.w);
	mat2 m = mat2(vec2(ca, sa), vec2(-sa, ca));
	vec2 p = m * q;
	float r = length(q);
	float n = bosse(p, d.y);
	// bords fondus, effilochés par un bruit plus fin
	float eff = texture(bruit, p * 0.5 + d.y * 5.0).r - 0.5;
	float e = r + (0.5 - n) * 1.0 + eff * 0.35 * r;
	float a = (1.0 - smoothstep(0.12, 0.92, e)) * (1.0 - smoothstep(0.7, 1.0, r));
	// normale : boule + bosses
	float w = 0.12;
	vec2 g = vec2(bosse(p + vec2(w, 0.0), d.y) - n, bosse(p + vec2(0.0, w), d.y) - n) / w;
	g = g * m;
	vec3 no = normalize(vec3(q * 0.8 - g * 0.34, sqrt(max(0.08, 1.0 - r * r))));
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(no, 0.0)).xyz);
	float l = dot(nw, soleil) * 0.45 + dot(dehors, soleil) * 0.55;
	l = smoothstep(-0.6, 0.85, l) * mix(0.85, 1.06, smoothstep(0.3, 0.65, n));
	vec3 c = mix(sombre, clair, l) * mix(0.85, 1.1, smoothstep(-0.6, 0.8, nw.y));
	// flammes : bleu au plus près du jet
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vf = foyer - wp;
	float pres = lueur / (1.0 + dot(vf, vf) / 900.0) * (0.55 + 0.45 * dot(nw, normalize(vf)));
	c += vec3(0.05, 0.28, 1.0) * max(pres, 0.0) * 1.7;
	float ch = clamp(d.z * (0.55 + 0.9 * n), 0.0, 1.0);
	c = mix(c, mix(vec3(0.06, 0.32, 1.5), vec3(1.5, 2.2, 2.8), smoothstep(0.45, 0.95, ch)), smoothstep(0.05, 0.5, ch));
	// fondu au contact du sol et de la caméra
	float z = texture(prof, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ecart = VERTEX.z - v.z / v.w;
	a *= clamp(ecart / (taille * 0.35), 0.0, 1.0) * smoothstep(1.0, 14.0, -VERTEX.z);
	ALBEDO = c;
	ALPHA = a * d.x * 0.80;
}
