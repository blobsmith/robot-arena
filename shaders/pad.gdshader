shader_type spatial;
// Dalle du pas de tir : béton coulé en plaques (joints, fissures, taches, brûlures, lignes peintes),
// et sous les réacteurs une grille d'acier au-dessus d une fosse à flammes. La fosse est calculée, il n y a pas de trou.

uniform vec2 centre;
uniform vec2 demi = vec2(39.0, 31.0);      // demi-taille de la dalle (pour la ligne du bord)
uniform vec2 decale = vec2(4.0, 0.0);      // centre de la dalle par rapport à la navette
uniform vec2 grille = vec2(17.0, 10.0);    // demi-taille de la grille (0 : pas de grille)
uniform vec2 reacteur = vec2(9.35, 0.0);
uniform vec3 beton : source_color = vec3(0.60, 0.59, 0.57);
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// ligne répétée tous les pas, de demi-largeur l, adoucie selon la distance
float raie(float x, float pas, float l, float f) {
	float d = abs(fract(x / pas + 0.5) - 0.5) * pas;
	return (1.0 - smoothstep(l - f * 0.5, l + f * 0.5 + 0.0005, d));
}

float relief_beton(vec2 q) {
	return texture(bruit, q * 0.9).r * 0.5 + texture(bruit, q * 3.1 + 0.3).r * 0.3 + texture(bruit, q * 0.21 + 0.6).r * 0.6;
}

void fragment() {
	vec2 q = wp.xz - centre;
	bool dessus = wn.y > 0.5;
	if (!dessus) q = abs(wn.x) > 0.5 ? vec2(wp.z, wp.y * 2.0) : vec2(wp.x, wp.y * 2.0);
	vec2 fw = fwidth(q);
	float f = max(fw.x, fw.y);
	vec3 no = wn;
	vec3 c;
	float rug = 0.9;
	float met = 0.0;
	float brul = 0.0;
	vec2 bord = abs(q) - grille;
	float dg = max(bord.x, bord.y);
	if (dessus && grille.x > 0.0 && dg < 0.0) {
		// ---------- grille d acier
		vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
		vec2 pente = v.xz / max(-v.y, 0.05);
		float tache = texture(bruit, q * 0.17).r;
		float grain = texture(bruit, q * 2.7).r;
		float chaud = exp(-dot(abs(q) - reacteur, abs(q) - reacteur) / 22.0);
		vec3 acier = mix(vec3(0.30, 0.31, 0.33), vec3(0.17, 0.085, 0.045), smoothstep(0.45, 0.7, tache * 0.7 + grain * 0.3));
		acier = mix(acier, mix(vec3(0.10, 0.10, 0.16), vec3(0.22, 0.13, 0.07), grain), chaud * 0.8);       // acier bleui par la chaleur
		float cadre = max(raie(q.x, 3.4, 0.07, fw.x), raie(q.y, 2.5, 0.07, fw.y));
		float rive = smoothstep(-0.55, -0.55 + f + 0.002, dg);
		float plein = max(cadre, rive);
		float cou = plein;
		float ombre = 1.0;
		if (plein < 0.99) {
			for (int i = 0; i < 6; i++) {
				float h = float(i) * 0.016;
				vec2 p = q + pente * h;
				float b = max(raie(p.y, 0.15, 0.014, fw.y), i < 3 ? raie(p.x, 0.60, 0.012, fw.x) : 0.0);
				if (b > cou) { ombre = mix(ombre, 1.0 - float(i) * 0.14, b - cou); cou = b; }
			}
		}
		// de loin, les barreaux deviennent une teinte moyenne
		float loin = smoothstep(0.04, 0.16, f);
		cou = mix(cou, max(plein, clamp(0.25 + 0.06 * length(pente), 0.0, 0.85)), loin);
		// fosse : fond, parois et poutres porteuses
		vec2 fond = q + pente * 5.0;
		vec2 par = (grille - q * sign(pente)) / max(abs(pente), vec2(0.001));
		float prof = min(5.0, min(par.x, par.y));
		vec2 tp = q + pente * prof;
		float n2 = texture(bruit, (prof < 4.99 ? vec2(tp.x + tp.y, prof) : tp) * 0.3).r;
		vec3 fosse = vec3(0.050, 0.047, 0.045) * (0.5 + n2) * mix(1.0, 0.35, prof / 5.0);
		fosse += vec3(0.10, 0.032, 0.008) * raie(tp.x + tp.y, 4.0, 0.10, 0.03) * step(prof, 4.9) * step(1.4, prof) * step(prof, 1.7);
		vec2 pb = q + pente * 0.5;
		fosse = mix(fosse, vec3(0.045, 0.04, 0.038), max(raie(pb.x, 3.4, 0.16, f), raie(pb.y, 2.5, 0.12, f)) * 0.9);
		float ray = step(0.5, fract((q.x + q.y) * 0.62));
		vec3 bande = mix(vec3(0.03), vec3(0.72, 0.46, 0.03), ray) * (0.55 + 0.6 * grain);
		bande = mix(bande, vec3(0.16, 0.09, 0.05), smoothstep(0.50, 0.62, tache * 0.5 + grain * 0.5));
		c = mix(fosse, mix(acier * (0.75 + 0.5 * grain), bande, rive) * ombre, cou);
		met = cou * (1.0 - rive) * 0.55;
		rug = mix(0.95, 0.42 + 0.3 * grain, cou);
		brul = chaud * 0.35 * cou;
	} else {
		// ---------- béton
		vec2 pl = floor(q / 6.0 + 0.5);
		float ton = fract(sin(dot(pl, vec2(12.9, 78.2))) * 43758.5);
		float gros = texture(bruit, q * 0.035 + ton).r;
		float moy = texture(bruit, q * 0.23).r;
		float fin = texture(bruit, q * 1.7).r;
		float gra = texture(bruit, q * 6.3).r;
		c = beton * (0.80 + 0.22 * ton) * mix(0.72, 1.15, smoothstep(0.3, 0.7, gros * 0.5 + moy * 0.5)) * (0.90 + 0.2 * gra);
		// gravier du béton, où la surface est usée
		float use = smoothstep(0.52, 0.66, moy * 0.6 + fin * 0.4);
		c = mix(c, beton * mix(0.45, 1.25, smoothstep(0.35, 0.65, gra)), use * 0.45);
		// joints entre les plaques, ébréchés
		float ech = (fin - 0.5) * 0.10 + (moy - 0.5) * 0.06;
		float joint = max(raie(q.x + 3.0, 6.0, 0.035 + max(ech, 0.0), fw.x), raie(q.y + 3.0, 6.0, 0.035 + max(ech, 0.0), fw.y));
		// fissures
		float fz = abs(texture(bruit, q * 0.052 + 0.37).r + (moy - 0.5) * 0.14 - 0.5);
		float fis = (1.0 - smoothstep(0.0012, 0.0045 + f * 0.05, fz)) * step(0.45, ton);
		c *= 1.0 - 0.75 * max(joint, fis * 0.85);
		// coulures d huile et traces de roues
		c *= mix(1.0, 0.42, smoothstep(0.62, 0.74, gros * 0.55 + moy * 0.45));
		rug = mix(0.92, 0.6, smoothstep(0.62, 0.74, gros * 0.55 + moy * 0.45));
		if (dessus && grille.x > 0.0) {
			float tr = max(raie(q.y - 24.6 + (gros - 0.5), 400.0, 0.24, 0.12), raie(q.y - 26.8 + (gros - 0.5), 400.0, 0.24, 0.12));
			c *= 1.0 - 0.45 * tr * smoothstep(0.35, 0.6, moy);
			// brûlures projetées hors de la fosse par les réacteurs
			float r = length(max(bord, 0.0));
			float an = atan(q.y, q.x);
			float jet = texture(bruit, vec2(an * 2.2, r * 0.012)).r * 0.65 + texture(bruit, vec2(an * 7.0, r * 0.03)).r * 0.35;
			brul = (1.0 - smoothstep(0.0, 4.0 + 17.0 * smoothstep(0.35, 0.68, jet), r)) * (0.55 + 0.6 * moy);
			// lignes peintes : bord de la dalle, et zone dangereuse autour de la grille
			vec2 eb = demi - abs(q - decale);
			float db = min(eb.x, eb.y);
			float lig = 1.0 - smoothstep(0.11, 0.11 + f + 0.003, abs(db - 1.3));
			float zone = (1.0 - smoothstep(0.16, 0.16 + f + 0.003, abs(dg - 1.6))) * step(0.45, fract((q.x + q.y) * 0.31));
			float ecaille = 1.0 - smoothstep(0.50, 0.60, moy * 0.45 + fin * 0.55);
			c = mix(c, vec3(0.75, 0.47, 0.04) * (0.7 + 0.4 * gra), max(lig, zone) * ecaille * 0.9);
		}
		float pres = 1.0 - smoothstep(0.01, 0.06, f);
		if (dessus && pres > 0.0) {
			float e = 0.03;
			float h0 = relief_beton(q);
			vec2 g = vec2(relief_beton(q + vec2(e, 0.0)) - h0, relief_beton(q + vec2(0.0, e)) - h0) / e;
			no = normalize(vec3(-g.x * 0.035 * pres, 1.0, -g.y * 0.035 * pres));
		}
	}
	c = mix(c, vec3(0.022, 0.020, 0.019), clamp(brul, 0.0, 0.92));
	ALBEDO = c;
	ROUGHNESS = rug;
	METALLIC = met;
	SPECULAR = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(no, 0.0)).xyz);
}
