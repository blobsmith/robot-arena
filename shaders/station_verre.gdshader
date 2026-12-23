shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Grandes baies transparentes : verre sombre et presque invisible de face, miroir de biais, fines armatures et traces.
uniform vec3 teinte : source_color = vec3(0.05, 0.12, 0.14);
uniform vec2 maille = vec2(4.6, 3.4);
uniform float opaque = 0.16;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	float px = max(length(fwidth(UV)) * 0.7, 0.001);
	vec2 q = abs(fract(UV / maille + 0.5) - 0.5) * maille;
	float fin = (1.0 - smoothstep(0.09, 0.09 + px, min(q.x, q.y))) * clamp(0.35 / px, 0.0, 1.0);
	float f = pow(1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0), 3.0);
	float sale = smoothstep(0.4, 0.85, texture(bruit, UV * 0.05).r * 0.6 + texture(bruit, vec2(UV.x * 0.4, UV.y * 0.03)).r * 0.4);
	ALBEDO = mix(teinte * 0.35, vec3(0.16, 0.17, 0.18), max(fin, sale * 0.15));
	METALLIC = 0.7 * fin;
	ROUGHNESS = mix(0.04 + 0.2 * sale, 0.4, fin);
	SPECULAR = 0.9;
	EMISSION = teinte * 0.10 * f;
	ALPHA = clamp(max(opaque + 0.55 * f + 0.14 * sale, fin), 0.0, 1.0);
}
