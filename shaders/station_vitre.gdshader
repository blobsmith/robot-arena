shader_type spatial;
// Vitre opaque derrière laquelle on voit de vraies pièces : le rayon du regard est prolongé dans une boîte (sol, plafond, murs, fond),
// avec meubles, écrans, silhouettes et stores. La vitre reflète, plus fort de biais. UV en mètres.

uniform vec3 salle = vec3(7.0, 3.6, 7.0);    // largeur, hauteur, profondeur d une pièce
uniform vec2 decal = vec2(0.0);
uniform float force = 1.0;
uniform float eteint = 0.16;                 // part des pièces éteintes
uniform float monte = 2.33;                  // écart entre deux montants (mètres)
uniform float chaud = 0.55;                  // part de lumière chaude
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

float hash(vec2 p) { return fract(sin(dot(mod(p, 977.0), vec2(127.1, 311.7))) * 43758.5453); }
float boite(vec2 p, vec2 a, vec2 b, float w) { vec2 s = smoothstep(a - w, a + w, p) * (1.0 - smoothstep(b - w, b + w, p)); return s.x * s.y; }

void fragment() {
	vec2 p = UV + decal;
	float px = max(length(fwidth(p)) * 0.7, 0.001);
	vec3 N = normalize(NORMAL);
	vec3 a1 = dFdx(VERTEX);
	vec3 a2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV);
	vec2 u2 = dFdy(UV);
	vec3 b2 = cross(a2, N);
	vec3 b1 = cross(N, a1);
	vec3 T = normalize(b2 * u1.x + b1 * u2.x);
	vec3 B = normalize(b2 * u1.y + b1 * u2.y);
	// le repère (T, B) est orienté comme les UV sur la surface vue
	float s0 = sign(dot(T, a1) * u1.x + dot(T, a2) * u2.x);
	float s1 = sign(dot(B, a1) * u1.y + dot(B, a2) * u2.y);
	vec3 v = -VIEW;
	vec3 d = vec3(dot(v, T) * s0, dot(v, B) * s1, max(-dot(v, N), 0.06));

	vec2 id = floor(p / salle.xy);
	vec3 o = vec3(fract(p / salle.xy) * salle.xy, 0.0);
	float h1 = hash(id + 1.7);
	float h2 = hash(id + 9.3);
	float h3 = hash(id + 17.9);
	vec3 inv = 1.0 / (d + vec3(1e-5));
	vec3 mur = max((step(vec3(0.0), d) * salle - o) * inv, vec3(0.0));
	float dist = min(mur.x, min(mur.y, mur.z));
	vec3 hit = o + d * dist;
	vec3 u = hit / salle;
	float w = 0.02 + px * 0.12;
	vec3 ton = h2 < chaud ? mix(vec3(1.0, 0.66, 0.36), vec3(1.0, 0.82, 0.60), h3) : mix(vec3(0.62, 0.82, 1.0), vec3(0.86, 0.95, 1.0), h3);
	float plaf = exp(-(salle.y - hit.y) * 0.32);          // la lumière tombe du plafond
	vec3 c;
	if (mur.y <= mur.x && mur.y <= mur.z) {
		if (d.y > 0.0) {      // plafond : dalles et rampes lumineuses
			float rampe = boite(vec2(fract(u.x * 2.0), u.z), vec2(0.30, 0.12), vec2(0.70, 0.88), 0.03);
			c = ton * (0.16 + 2.6 * rampe);
		} else {              // sol sombre qui renvoie les rampes
			c = ton * (0.07 + 0.22 * boite(vec2(fract(u.x * 2.0), u.z), vec2(0.2, 0.05), vec2(0.8, 0.95), 0.18));
		}
	} else if (mur.z <= mur.x) {      // mur du fond : panneaux, porte, écrans
		vec2 q = hit.xy;
		c = ton * (0.20 + 0.34 * plaf) * (0.8 + 0.2 * step(0.05, fract(q.x / 1.4)));
		c *= 1.0 - 0.4 * step(q.y, 1.0);
		float px0 = salle.x * (0.15 + 0.5 * h1);
		c = mix(c, ton * 0.05, boite(q, vec2(px0, 0.0), vec2(px0 + 1.3, 2.3), w));
		for (int k = 0; k < 3; k++) {
			float e = hash(id * 1.9 + float(k) * 5.0);
			vec2 a = vec2(salle.x * (0.06 + 0.31 * float(k)) + e * 0.5, 1.45 + 0.3 * e);
			vec2 z = vec2(0.9 + e, 0.65);
			float ec = boite(q, a, a + z, w) * step(0.35, e);
			vec2 l = (q - a) / z;
			float ligne = step(0.45, fract(l.y * 7.0)) * step(l.x, 0.35 + 0.6 * hash(vec2(floor(l.y * 7.0), e * 90.0)));
			vec3 ce = e > 0.72 ? vec3(1.0, 0.45, 0.12) : vec3(0.18, 0.75, 1.0);
			c = mix(c, ce * (0.35 + 1.1 * ligne), ec);
		}
	} else {      // murs de côté : étagères et tuyaux
		c = ton * (0.14 + 0.26 * plaf) * (0.65 + 0.35 * step(0.12, fract(hit.y / 0.9))) * (0.75 + 0.25 * step(0.08, fract(hit.z / 1.6)));
	}
	c *= 1.0 - 0.45 * u.z;
	// meubles et silhouettes, sur deux plans dans la pièce
	for (int k = 0; k < 2; k++) {
		float z = salle.z * (k == 0 ? 0.60 : 0.28);
		float tz = z / d.z;
		if (tz > dist) continue;
		vec2 q = (o + d * tz).xy;
		float x = q.x / 1.35 + float(k) * 0.4;
		float ix = floor(x);
		float e = hash(vec2(ix + float(k) * 31.0, id.x * 3.0 + id.y * 7.0));
		float fx = (fract(x) - 0.5) * 1.35;
		float haut = (e < 0.55 ? 0.85 : 0.0) + (e < 0.18 ? 0.75 : 0.0);
		float obj = step(abs(fx), 0.62) * (1.0 - smoothstep(haut - w, haut + w, q.y)) * step(0.01, haut);
		float dess = (1.0 - smoothstep(0.03, 0.03 + w, abs(q.y - haut + 0.03))) * step(abs(fx), 0.62) * step(0.01, haut);
		float ecr = e > 0.18 && e < 0.42 ? boite(vec2(fx, q.y), vec2(-0.35, 0.98), vec2(0.35, 1.42), w) : 0.0;
		float per = 0.0;
		if (e > 0.80) {       // quelqu un debout
			vec2 b = vec2(fx - (e - 0.9) * 2.0, q.y);
			per = max(1.0 - smoothstep(0.24 - w, 0.24 + w, length(vec2(b.x, max(abs(b.y - 0.75) - 0.52, 0.0)))), 1.0 - smoothstep(0.14 - w, 0.14 + w, length(b - vec2(0.0, 1.70))));
		}
		c = mix(c, ton * 0.035, max(obj, per));
		c += ton * dess * 0.22;
		c = mix(c, vec3(0.20, 0.72, 1.0) * 0.9, ecr);
	}
	// pièces éteintes : seulement un écran ou une veilleuse
	float nuit = step(h1, eteint);
	c *= mix(0.62 + 0.75 * h3, 0.05, nuit);
	// stores baissés plus ou moins bas
	float bas = salle.y * (1.0 - 0.75 * h2) ;
	float store = step(0.74, h3) * smoothstep(bas - w, bas + w, o.y);
	float lame = smoothstep(0.25, 0.4, fract(o.y / 0.16));
	c = mix(c, ton * 0.20 * mix(lame, 0.7, smoothstep(0.03, 0.12, px)) * (1.0 - nuit), store * 0.92);

	// montants : un gros entre deux pièces, des fins entre deux vitres
	float fxm = abs(fract(p.x / monte + 0.5) - 0.5) * monte;
	float gm = min(o.x, salle.x - o.x);
	float fin = 1.0 - smoothstep(0.06, 0.06 + px, fxm);
	fin = max(fin, 1.0 - smoothstep(0.17, 0.17 + px, gm));
	fin = max(fin, 1.0 - smoothstep(0.10, 0.10 + px, min(o.y, salle.y - o.y)));
	fin *= clamp(0.5 / px, 0.0, 1.0);

	float f = pow(1.0 - clamp(dot(VIEW, N), 0.0, 1.0), 4.0);
	float sale = texture(bruit, p * 0.13).r;
	sale = smoothstep(0.45, 0.8, sale * 0.6 + texture(bruit, vec2(p.x * 0.7, p.y * 0.05)).r * 0.4);
	ALBEDO = mix(mix(vec3(0.012, 0.018, 0.022), vec3(0.10, 0.10, 0.095), sale * 0.35), vec3(0.13, 0.135, 0.145), fin);
	METALLIC = 0.6 * fin;
	ROUGHNESS = mix(0.05 + 0.25 * sale, 0.42, fin);
	SPECULAR = 0.8;
	EMISSION = c * force * (1.0 - fin) * (1.0 - 0.75 * f) * (1.0 - 0.35 * sale);
}
