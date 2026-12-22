shader_type spatial;
// Bouclier modelé (voir Ecran) : une nappe d alvéoles d énergie. Chacune a son heure de chute (mort) : elle clignote,
// se détache et tombe en rapetissant. Presque transparente au milieu pour ne pas gêner la visée.
// UV : -1..1 dans la forme. UV2 : distance au bord de l alvéole (1 = bord), numéro. CUSTOM0 : centre de l alvéole.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 couleur : source_color = vec3(0.25, 0.62, 1.0);
uniform float mort[80];
uniform float t = 0.0;                    // âge de la pièce
uniform float eclat = 0.0;
uniform float plein = 0.0;                // rampe, étage : plus visible, on marche dessus
uniform float apercu = 0.0;               // 1 : montrée avant d être projetée
uniform vec3 coup = vec3(0.0);
uniform float coup_t = 1.0;
varying vec3 lp;
varying flat float vie;                   // temps avant la chute (négatif : elle tombe)

float hasard(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	int k = int(UV2.y + 0.5);
	vie = apercu > 0.5 ? 9.0 : mort[k] - t;
	lp = VERTEX;
	float a = max(0.0, -vie);
	vec3 c = CUSTOM0.xyz;
	float n = float(k);
	VERTEX = c + (VERTEX - c) * clamp(1.0 - a / 0.9, 0.0, 1.0);
	vec3 bas = inverse(mat3(MODEL_MATRIX)) * vec3((hasard(n) - 0.5) * 1.6 * a, -2.6 * a * a, (hasard(n + 7.0) - 0.5) * 1.6 * a);
	VERTEX += bas;
}

void fragment() {
	float b = UV2.x;
	float bord = pow(pow(abs(UV.x), 5.0) + pow(abs(UV.y), 5.0), 0.2);
	float trait = smoothstep(0.86, 0.97, b);
	float halo = smoothstep(0.45, 1.0, b);
	float loin = smoothstep(0.6, 1.0, bord);
	float reste = 1.0 - clamp(coup_t, 0.0, 1.0);
	float d = distance(lp, coup);
	float tache = smoothstep(1.2, 0.0, d) * reste;
	float onde = smoothstep(0.22, 0.0, abs(d - (1.0 - reste) * 3.6)) * reste;
	float balaie = smoothstep(0.10, 0.0, abs(fract(UV.y * 0.5 - TIME * 0.45) - 0.5)) * 0.10;
	float a = trait * (0.16 + 0.30 * loin + 0.22 * plein) + halo * halo * (0.05 + 0.10 * loin + 0.10 * plein) + 0.035 + 0.05 * plein + balaie;
	a *= 1.0 + eclat * 1.6;
	a += tache * (0.4 + trait) + onde * 0.6;
	// sur le point de tomber : elle s échauffe ; en tombant : braise vive qui s éteint
	float chaud = smoothstep(0.55, 0.0, vie);
	a += chaud * (0.12 + 0.5 * trait) * (0.6 + 0.4 * sin(TIME * 40.0));
	if (vie < 0.0) a = (0.35 + 0.65 * halo) * clamp(1.0 + vie / 0.9, 0.0, 1.0);
	if (vie < -0.9) discard;
	a *= mix(1.0, 0.75, apercu);
	vec3 c = mix(couleur, vec3(1.0), clamp(trait * 0.25 + tache * 0.6 + eclat * 0.25 + chaud * 0.35, 0.0, 0.85));
	ALBEDO = c * 1.5;
	ALPHA = clamp(a, 0.0, 1.0);
}
