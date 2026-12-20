shader_type spatial;
// Balle traçante : un ruban tourné vers la caméra qui couvre tout le trajet.
// Coeur blanc brûlant, halo coloré, puis sillage de fumée chaude qui reste un instant en l air.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;

instance uniform vec4 teinte = vec4(1.0, 0.8, 0.4, 1.0);
instance uniform vec4 etat = vec4(0.0);        // tête (m), queue (m), force de la balle, force du sillage
instance uniform vec2 taille = vec2(1.0, 0.2); // longueur du trajet, demi-largeur du halo
varying float s;

void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz;
	vec3 d = normalize(MODEL_MATRIX[2].xyz);
	s = (VERTEX.z + 0.5) * taille.x;
	vec3 c = a + d * s;
	vec3 v = CAMERA_POSITION_WORLD - c;
	float larg = max(taille.y, length(v) * 0.005);   // de loin, la balle garde quelques pixels
	vec3 cote = normalize(cross(d, v) + vec3(1e-5));
	VERTEX = (VIEW_MATRIX * vec4(c + cote * VERTEX.x * 2.0 * larg, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float x2 = x * x;
	float u = (s - etat.y) / max(etat.x - etat.y, 0.01);
	float corps = u > 0.0 && u < 1.0 ? pow(u, 1.6) * smoothstep(1.0, 0.94, u) : 0.0;
	corps *= etat.z;
	float bord = 1.0 - smoothstep(0.7, 1.0, abs(x));
	float coeur = exp(-x2 * 55.0) * corps;
	float halo = exp(-x2 * 7.0) * bord * corps;
	// sillage : plus dense près de la balle, ondule un peu, se dissout
	float w = x + 0.16 * sin(s * 1.7) + 0.09 * sin(s * 4.3 + 1.0);
	float passe = step(s, etat.x);
	float sil = exp(-w * w * 26.0) * bord * passe * etat.w * smoothstep(0.0, 1.2, s) * (0.55 + 0.45 * sin(s * 0.9 + 2.0 * sin(s * 0.37)));
	vec3 col = mix(teinte.rgb, vec3(1.0, 0.97, 0.9), 0.65) * coeur * 14.0 + teinte.rgb * halo * 2.6;
	col += (vec3(0.62) + teinte.rgb * 0.2) * sil * 0.2;
	ALBEDO = col;
	ALPHA = clamp(coeur + halo * 0.25 + sil * 0.16, 0.0, 1.0);
}
