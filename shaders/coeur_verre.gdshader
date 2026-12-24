shader_type spatial;
render_mode unshaded;
// Le cœur du boss : un verre épais. On voit dedans : un foyer très chaud, un anneau mécanique, et des tuiles sombres sur la paroi du fond.
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float rayon = 0.756;
uniform float foyer_t = 1.0;      // taille du foyer (plus grand dans l œil)
instance uniform float pouls = 1.0;
varying vec3 lp;
varying vec3 oeil;
void vertex() { lp = VERTEX; oeil = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	vec3 p = lp / rayon;
	vec3 d = normalize(lp - oeil);
	// le foyer : plus le regard passe près du centre, plus c'est chaud
	vec3 foyer = vec3(0.0, 0.0, 0.05);
	float s = max(dot(foyer - p, d), 0.0);
	float dm = length(p + d * s - foyer) / foyer_t;
	// la paroi du fond, vue à travers le verre
	float tb = -dot(p, d);
	float h2 = dot(p, p) - tb * tb;
	vec3 q = p + d * (tb + sqrt(max(0.86 - h2, 0.0)));
	vec3 n = normalize(q);
	float th = acos(clamp(-n.z, -1.0, 1.0)) * 3.1;
	th += (texture(bruit, n.xy * 0.45).r - 0.5) * 0.9;
	float rg = floor(th);
	float nb = 5.0 + rg * 5.0;
	float ph = (atan(n.y, n.x) / TAU + 0.5) * nb + (texture(bruit, n.yx * 0.35 + 0.3).r - 0.5) * 2.2 + rg * 0.37 + TIME * 0.02 * (mod(rg, 2.0) * 2.0 - 1.0);
	vec2 cel = vec2(mod(floor(ph), nb), rg);
	vec2 b = abs(vec2(fract(ph), fract(th)) - 0.5);
	float al = h1(cel);
	float bord = 1.0 - smoothstep(0.28, 0.47, max(b.x, b.y) + (h1(cel + 7.0) - 0.5) * 0.10);          // 1 sur la tuile, 0 dans le joint
	float br = texture(bruit, q.xy * 0.55 + vec2(TIME * 0.02, -TIME * 0.03)).r;
	float br2 = texture(bruit, q.yx * 1.7 - vec2(TIME * 0.04, 0.0)).r;
	float pres = exp(-dm * dm * 3.2);                                    // la lumière du foyer sur la paroi
	vec3 joint = mix(vec3(0.26, 0.008, 0.005), vec3(0.95, 0.085, 0.035), pres);
	vec3 tuile = mix(vec3(0.075, 0.004, 0.003), vec3(0.46, 0.020, 0.011), al * 0.75 + br * 0.35) * (0.35 + 1.1 * pres);
	vec3 c = mix(joint * (0.25 + 0.75 * br2), tuile, bord);
	// un anneau de machine, à mi-profondeur : il glisse devant la paroi quand on tourne autour
	float ta = (-0.12 - p.z) / min(d.z, -0.05);
	vec2 a = (p + d * ta).xy;
	float ra = length(a);
	float an = atan(a.y, a.x) / TAU * 10.0;
	float anneau = smoothstep(0.545, 0.560, ra) * (1.0 - smoothstep(0.675, 0.690, ra)) * smoothstep(0.05, 0.08, abs(fract(an) - 0.5) * -1.0 + 0.5) * step(d.z, -0.05);
	vec3 metal = vec3(0.10, 0.007, 0.005) + vec3(0.85, 0.10, 0.035) * (1.0 - smoothstep(0.55, 0.60, ra));
	c = mix(c, metal, anneau * 0.85);
	// la chaleur, par-dessus tout
	float feu = 0.80 + 0.45 * br;
	c += (vec3(1.0, 0.055, 0.025) * exp(-dm * dm * 5.0) * 0.62 + vec3(1.0, 0.24, 0.10) * exp(-dm * dm * 18.0) * 0.72 + vec3(1.0, 0.80, 0.55) * exp(-dm * dm * 60.0) * 1.5) * feu;
	c *= 0.55 + 0.45 * pouls;
	// le verre : plus sombre au bord, avec un reflet froid
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	c *= mix(0.16, 1.0, smoothstep(0.05, 0.62, nv));
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float reflet = smoothstep(0.80, 0.97, dot(r, normalize(vec3(-0.45, 0.80, 0.40)))) * 0.10 + pow(1.0 - nv, 4.0) * 0.10;
	ALBEDO = c + vec3(0.95, 0.90, 0.88) * reflet;
}
