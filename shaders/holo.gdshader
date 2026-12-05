shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// écran holographique : cadre lumineux, lignes de balayage, grille fine, scintillement ; vire au vert quand le code est accepté

uniform vec4 col : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform float ok = 0.0;
uniform float power = 1.0;

void fragment() {
	vec2 uv = UV;
	float ex = min(uv.x, 1.0 - uv.x);
	float ey = min(uv.y, 1.0 - uv.y);
	float edge = max(smoothstep(0.025, 0.0, ex), smoothstep(0.04, 0.0, ey));
	// coins renforcés
	float corner = step(ex, 0.08) * step(ey, 0.12) * max(smoothstep(0.05, 0.0, ex), smoothstep(0.08, 0.0, ey));
	float scan = 0.5 + 0.5 * sin(uv.y * 180.0 - TIME * 5.0);
	float sweep = smoothstep(0.06, 0.0, abs(fract(uv.y - TIME * 0.35) - 0.5));
	float grid = step(0.97, fract(uv.x * 18.0)) + step(0.95, fract(uv.y * 10.0));
	float fl = 0.88 + 0.12 * sin(TIME * 23.0) * sin(TIME * 7.3);
	vec3 c = mix(col.rgb, vec3(0.3, 1.0, 0.5), ok);
	float a = (0.08 + 0.1 * scan + 0.08 * grid + 0.25 * sweep + 1.2 * edge + 1.5 * corner) * fl * power;
	ALBEDO = c * a;
}
