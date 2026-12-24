shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// La planète géante et son anneau, calculés pour chaque point du ciel, toujours derrière tout le reste.
// Unité : le rayon de la planète. Notre lune est à « loin » rayons d elle, dans la partie rocheuse de l anneau, un peu au-dessus de son plan.

uniform vec3 vers = vec3(0.0, 0.3, -1.0);        // direction de la planète
uniform vec3 axe = vec3(0.0, 1.0, 0.0);          // axe de l anneau, du côté où l on est
uniform vec3 soleil = vec3(0.84, 0.41, 0.36);
uniform float loin = 4.2;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz * 10.0, 1.0);
	POSITION.z = POSITION.w * 0.0000001;      // au fond de l image
}

float h1(vec2 p) { return fract(sin(dot(mod(p, 733.0), vec2(127.1, 311.7))) * 43758.5453); }
float br(vec2 p, float l) { return textureLod(bruit, p, l).r; }

// l anneau à la distance r du centre : épaisseur (x) et teinte (y)
vec2 anneau(float r) {
	float fin = br(vec2(r * 0.83, 0.31), 0.0) * 0.55 + br(vec2(r * 2.9, 0.67), 0.0) * 0.45;
	float d = smoothstep(1.42, 1.62, r) * (1.0 - smoothstep(3.02, 3.10, r)) * (0.30 + 1.1 * smoothstep(0.30, 0.66, fin));
	d *= 1.0 - 0.93 * smoothstep(0.045, 0.030, abs(r - 2.24));
	d *= 1.0 - 0.75 * smoothstep(0.020, 0.012, abs(r - 2.71));
	d += smoothstep(3.20, 3.34, r) * (1.0 - smoothstep(4.7, 6.2, r)) * (0.10 + 0.42 * smoothstep(0.35, 0.65, fin));      // la ceinture de rochers
	return vec2(clamp(d, 0.0, 0.96), br(vec2(r * 0.31, 0.12), 0.0));
}

// rochers trop loin pour être modelés : un point par case de l anneau
float rochers(vec3 D, vec3 Q, vec3 P, vec3 N, vec3 X, vec3 Y, float t, float px) {
	float s = 0.0;
	for (int k = 0; k < 3; k++) {
		float m = k == 0 ? 0.22 : (k == 1 ? 0.09 : 0.04);
		vec2 q = vec2(dot(Q, X), dot(Q, Y)) / m;
		vec2 c = floor(q);
		float h = h1(c + float(k) * 17.0);
		if (h < 0.45) continue;
		vec2 o = c + 0.5 + (vec2(h1(c + 3.1), h1(c + 7.7)) - 0.5) * 0.7;
		vec3 w = P + (X * o.x + Y * o.y) * m;
		float dist = length(w);
		float ray = m * 0.020 * (0.4 + 2.2 * pow(h1(c + 11.0), 4.0)) / dist;
		ray = min(ray, 0.0016);
		float e = max(ray, px * 0.7);
		s = max(s, smoothstep(e * 1.25, e * 0.6, length(D - w / dist)) * min(1.0, ray * ray / (e * e) * 3.0) * smoothstep(0.8, 1.8, dist));
	}
	return s;
}

void fragment() {
	vec3 D = normalize(dir);
	vec3 V = normalize(vers);
	vec3 N = normalize(axe);
	vec3 S = normalize(soleil);
	float px = length(fwidth(D)) * 0.6;
	vec3 P = V * loin;
	vec3 X = normalize(cross(N, V));
	vec3 Y = cross(N, X);

	// ---- la planète
	float b = dot(D, P);
	float ecart = b > 0.0 ? sqrt(max(loin * loin - b * b, 0.0)) : 99.0;      // du centre à la ligne de vue
	float bord = max(px * loin, 0.0015);
	float ap = 1.0 - smoothstep(1.0 - bord, 1.0 + bord, ecart);
	float ts = b - sqrt(max(1.0 - ecart * ecart, 0.0));
	vec3 cp = vec3(0.0);
	if (ap > 0.0) {
		vec3 n = normalize(D * ts - P);
		float la = dot(n, N);
		float lo = atan(dot(n, X), dot(n, Y)) / TAU;
		float cl = sqrt(max(1.0 - la * la, 0.0));
		float bl = la * 0.9 + 0.013 * sin(la * 31.0);
		// remous : le bruit est étiré le long des bandes, décalé d une bande à l autre
		vec2 u = vec2(lo * 4.0 + sin(la * 23.0) * 0.12, la * 1.5);
		float t1 = br(u, 1.0);
		float t2 = br(u * vec2(3.0, 4.0) + vec2(t1 * 0.35, 0.2), 0.0);
		float bande = br(vec2(0.21, bl * 0.62 + 0.45 + (t1 - 0.5) * 0.035 + (t2 - 0.5) * 0.018), 0.0) * 0.6 + br(vec2(0.73, bl * 2.1 + (t2 - 0.5) * 0.06), 0.0) * 0.4;
		vec3 c = mix(vec3(0.045, 0.085, 0.16), vec3(0.16, 0.24, 0.33), smoothstep(0.32, 0.50, bande));
		c = mix(c, vec3(0.62, 0.60, 0.55), smoothstep(0.50, 0.66, bande) * 0.85);
		c = mix(c, vec3(0.36, 0.17, 0.10), smoothstep(0.10, 0.0, abs(la + 0.19 + (t1 - 0.5) * 0.05)) * 0.55 * smoothstep(0.35, 0.6, t2));      // ceinture rouille
		c *= 0.62 + 0.76 * br(u * vec2(7.0, 11.0) + vec2(t2 * 0.25, 0.6), 0.0);
		// une grande tempête
		vec2 q = vec2((fract(lo - 0.02 + 0.5) - 0.5) * TAU * cl, la + 0.36) / vec2(0.21, 0.085);
		float e = length(q);
		float tour = br(vec2(atan(q.y, q.x) / TAU * 2.0 + e * 0.8, e * 0.35), 0.0);
		c = mix(c, mix(vec3(0.72, 0.66, 0.58), vec3(0.30, 0.13, 0.08), smoothstep(0.25, 0.8, e + (tour - 0.5) * 0.7)), smoothstep(1.12, 0.85, e));
		c = mix(c, vec3(0.05, 0.08, 0.14), smoothstep(0.72, 0.98, abs(la)) * 0.6);
		// lumière : jour, pénombre rougeâtre, ombre de l anneau
		float l = dot(n, S);
		float jour = smoothstep(-0.06, 0.30, l) * (0.30 + 0.70 * max(l, 0.0));
		float sn = dot(S, N);
		float to = -la / (abs(sn) < 0.02 ? 0.02 : sn);
		if (to > 0.0) jour *= 1.0 - 0.80 * anneau(length(n + S * to)).x;
		float face = max(-dot(n, D), 0.0);
		cp = c * jour * (0.35 + 0.65 * pow(face, 0.45)) * 1.7;
		cp += vec3(0.20, 0.36, 0.62) * pow(1.0 - face, 3.0) * smoothstep(-0.15, 0.5, l) * 0.55;
	}
	vec4 r = vec4(cp * ap, ap);
	// voile d air au bord éclairé
	if (ecart > 1.0 && ecart < 1.12) {
		vec3 n = normalize(D * b - P);
		float g = exp(-(ecart - 1.0) * 60.0) * smoothstep(-0.1, 0.6, dot(n, S)) * 0.30 * (1.0 - ap);
		r += vec4(vec3(0.22, 0.42, 0.75) * g, 0.0);
	}

	// ---- l anneau
	float dn = dot(D, N);
	float t = dot(P, N) / (abs(dn) < 0.00001 ? 0.00001 : dn);
	if (t > 0.0 && t < 14.0) {
		vec3 Q = D * t - P;
		float ra = length(Q);
		if (ra > 1.4 && ra < 6.2) {
			vec2 a = anneau(ra);
			float loc = br(vec2(atan(dot(Q, X), dot(Q, Y)) * 1.6, ra * 1.1), 0.0);
			float ceinture = smoothstep(3.1, 3.4, ra);
			float al = a.x * mix(1.0, 0.45 + 0.9 * smoothstep(0.35, 0.7, loc), ceinture);
			al *= mix(1.0, smoothstep(0.7, 3.4, t), ceinture);      // autour de nous, on voit les rochers et non un voile
			vec3 c = mix(vec3(0.33, 0.30, 0.28), vec3(0.74, 0.70, 0.64), smoothstep(0.32, 0.66, a.y));
			c = mix(c, vec3(0.44, 0.24, 0.15), smoothstep(0.55, 0.72, br(vec2(ra * 0.57, 0.83), 0.0)) * 0.55);
			float ro = ceinture * rochers(D, Q, P, N, X, Y, t, px);
			// ombre de la planète
			float so = dot(Q, S);
			float omb = so < 0.0 ? smoothstep(0.96, 1.03, length(Q - S * so)) : 1.0;
			float lum = (0.55 + 0.45 * abs(dot(S, N))) * mix(0.02, 1.0, omb);
			vec4 an = vec4(c * lum * 0.85 * al, al);
			an = mix(an, vec4(vec3(0.62, 0.59, 0.55) * lum, 1.0), ro);
			if (t < ts || ecart >= 1.0) r = an + r * (1.0 - an.a);
			else r = r + an * (1.0 - r.a);
		}
	}
	if (r.a < 0.002 && r.b < 0.002) discard;
	ALPHA = clamp(max(r.a, max(r.b, r.r)), 0.0, 1.0);
	ALBEDO = r.rgb / max(ALPHA, 0.001);
}
