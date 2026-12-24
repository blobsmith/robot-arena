shader_type spatial;
// Rayon porteur de la navette : une colonne de brume lumineuse bleue, sans bord net, traversée de nappes d autres couleurs
// qui naissent et s effacent. Le volume est parcouru le long du regard : ce qui est dedans est vraiment dans la lumière.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float force = 0.0;
uniform float front = 1.0;      // 0 : tout en haut, 1 : jusqu au sol
uniform float sens = 1.0;       // la lumière monte (1) ou descend (-1)
uniform float haut = 9.9;
uniform float r_bas = 2.7;
uniform float r_haut = 1.9;
uniform float dense = 1.0;
const float BORD = 4.6;         // rayon du volume dessiné
const int PAS = 16;
varying vec3 oeil;
varying vec3 ici;

void vertex() {
	oeil = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	ici = VERTEX;
}

float nappe(vec3 p, vec3 f, float t) { return smoothstep(0.48, 1.0, 0.5 + 0.5 * sin(p.x * f.x + p.y * f.y + t) * cos(p.z * f.z - p.y * f.y * 0.6 + t * 0.7)); }
float vie(float t) { return smoothstep(0.15, 0.95, 0.5 + 0.5 * sin(t)); }

void fragment() {
	vec3 d = normalize(ici - oeil);
	// entrée et sortie du cylindre
	float a = max(dot(d.xz, d.xz), 1e-5);
	float b = dot(oeil.xz, d.xz);
	float disc = b * b - a * (dot(oeil.xz, oeil.xz) - BORD * BORD);
	if (disc <= 0.0) discard;
	float t0 = (-b - sqrt(disc)) / a;
	float t1 = (-b + sqrt(disc)) / a;
	float dy = abs(d.y) < 1e-4 ? 1e-4 : d.y;
	float y0 = -oeil.y / dy;
	float y1 = (haut - oeil.y) / dy;
	t0 = max(max(t0, min(y0, y1)), 0.0);
	t1 = min(t1, max(y0, y1));
	// ce qui est devant le fond arrête le regard
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(prof, SCREEN_UV).r, 1.0);
	vec3 m = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	t1 = min(t1, dot(m - oeil, d));
	if (t1 <= t0) discard;
	float dt = (t1 - t0) / float(PAS);
	float T = TIME;
	vec3 som = vec3(0.0);
	float passe = 1.0;
	for (int i = 0; i < PAS; i++) {
		vec3 p = oeil + d * (t0 + (float(i) + 0.5) * dt);
		float h = p.y / haut;
		float q = length(p.xz) / mix(r_bas, r_haut, h);
		float dens = exp(-q * q * q * 1.9) * smoothstep(BORD, BORD * 0.62, length(p.xz));
		dens *= smoothstep(1.0 - front * 1.12, 1.0 - front * 1.12 + 0.12, h);
		vec3 g = p - vec3(0.0, T * 0.85 * sens, 0.0);
		float n1 = textureLod(bruit, vec2(g.x * 0.055 + g.z * 0.03, g.y * 0.035), 1.0).r;
		float n2 = textureLod(bruit, vec2(g.z * 0.06 - g.x * 0.02 + 0.37, g.y * 0.05 + T * 0.01), 1.0).r;
		dens *= 1.0 + 1.6 * smoothstep(0.78, 1.0, h);      // plus dense à la source
		dens *= 0.35 + 1.5 * smoothstep(0.25, 0.8, n1 * 0.5 + n2 * 0.5);
		vec3 w = g * vec3(1.0, 0.7, 1.0) + (vec3(n1, n2, n1 + n2 - 0.5) - 0.5) * 5.0;      // nappes déformées
		vec3 c = mix(vec3(0.01, 0.09, 0.95), vec3(0.06, 0.36, 1.0), smoothstep(0.3, 0.75, n2));
		c = mix(c, vec3(1.00, 0.76, 0.12), 0.71 * vie(T * 0.61) * nappe(w, vec3(1.1, 0.9, 1.3), 0.3 + T * 0.2));
		c = mix(c, vec3(0.52, 0.10, 1.00), 0.76 * vie(T * 0.47 + 1.4) * nappe(w, vec3(1.3, 0.7, 1.0), 2.1 - T * 0.17));
		c = mix(c, vec3(0.08, 0.95, 0.36), 0.66 * vie(T * 0.53 + 2.9) * nappe(w, vec3(0.9, 1.1, 1.4), 4.0 + T * 0.13));
		c = mix(c, vec3(1.00, 0.26, 0.60), 0.71 * vie(T * 0.57 + 4.1) * nappe(w, vec3(1.5, 0.8, 0.9), 5.2 - T * 0.21));
		c = mix(c, vec3(0.42, 0.19, 0.06), 0.76 * vie(T * 0.43 + 5.3) * nappe(w, vec3(1.0, 1.0, 1.1), 1.2 + T * 0.15));
		float k = 1.0 - exp(-dens * dt * 0.34 * force * dense);
		som += c * passe * k * (1.0 + 0.5 * exp(-q * q * 5.0));
		passe *= 1.0 - k;
	}
	float al = 1.0 - passe;
	if (al < 0.002) discard;
	ALBEDO = som / al * 1.25;
	ALPHA = al;
}
