shader_type canvas_item;
// Image de la caméra du robot quand la liaison faiblit : neige, lignes décalées, couleurs séparées
uniform sampler2D ecran : hint_screen_texture, filter_linear, repeat_disable;
uniform float force = 0.0;      // 0 = image nette, 1 = limite de la carte, 2 = signal perdu

float h1(float p) { return fract(sin(p * 91.345) * 47453.545); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void fragment() {
	float f = min(force, 1.0);
	float g = clamp(force - 1.0, 0.0, 1.0);
	float t = floor(TIME * 24.0);
	vec2 uv = SCREEN_UV;
	// bandes horizontales qui se décalent, par à-coups
	float bande = floor(uv.y * mix(14.0, 46.0, h1(t)));
	float saute = step(1.0 - 0.10 * f - 0.28 * f * f - 0.3 * g, h2(vec2(bande, t)));
	uv.x += saute * (h2(vec2(bande, t + 7.0)) - 0.5) * (0.03 + 0.12 * f + 0.2 * g);
	uv.x += sin(uv.y * 40.0 + TIME * 9.0) * 0.0016 * f * f;
	// l image roule de temps en temps
	float roule = step(0.93, h1(floor(TIME * 1.7))) * f * f + g * step(0.7, h1(floor(TIME * 3.0)));
	uv.y = fract(uv.y + roule * 0.12 * h1(t + 3.0));
	float ec = 0.0012 * f + 0.005 * f * f + 0.012 * g;
	vec3 c = vec3(texture(ecran, uv + vec2(ec, 0.0)).r, texture(ecran, uv).g, texture(ecran, uv - vec2(ec, 0.0)).b);
	float gris = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, vec3(gris), 0.7 * f);
	// neige, plus dense dans les bandes décalées
	vec2 px = floor(FRAGCOORD.xy / 2.0);
	float n = h2(px + vec2(t * 17.0, t * 31.0));
	c = mix(c, vec3(n * 0.85), clamp(0.05 * f + 0.33 * f * f + 0.32 * g + saute * 0.35 * f, 0.0, 0.92));
	// lignes de balayage et barre claire qui descend
	c *= 1.0 - 0.16 * f * step(0.5, fract(FRAGCOORD.y / 4.0));
	float b = fract(uv.y - TIME * 0.23);
	c += 0.10 * f * smoothstep(0.90, 1.0, b);
	c *= 1.0 - 0.25 * f * h1(t + 11.0);
	COLOR = vec4(c, 1.0);
}
