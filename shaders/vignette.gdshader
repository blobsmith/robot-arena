shader_type canvas_item;
// Bords d'écran : givre (bleu glacé, contour irrégulier) ou dégâts (rouge)
uniform float amount = 0.0;
uniform vec4 col : source_color = vec4(0.75, 0.9, 1.0, 0.6);
uniform float crystals = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	if (amount <= 0.001) discard;
	vec2 p = UV * 2.0 - 1.0;
	float d = max(abs(p.x), abs(p.y)) * 0.6 + length(p) * 0.4;
	vec2 q = UV * vec2(16.0, 9.0);
	float n = noise(q * 1.5) * 0.6 + noise(q * 4.0) * 0.3 + noise(q * 11.0) * 0.1;
	float edge = d + (n - 0.5) * 0.25 * crystals;
	float a = smoothstep(1.12 - amount * 0.5, 1.2, edge);
	// fines aiguilles de givre près du bord
	float fr = crystals * smoothstep(0.55, 0.9, noise(q * 9.0 + vec2(n * 3.0))) * smoothstep(1.0 - amount * 0.6, 1.15, edge);
	COLOR = vec4(col.rgb + fr * 0.2, clamp(a + fr * 0.4, 0.0, 1.0) * col.a);
}
