shader_type spatial;
// Tir de chasseur : un ruban lumineux toujours tourné vers la caméra. Cœur blanc, gaine colorée, traîne qui s effiloche.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

varying flat vec3 teinte;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 a = MODEL_MATRIX[1].xyz;            // l axe porte la longueur
	float l = max(length(MODEL_MATRIX[0].xyz), 0.001);      // et l autre, la largeur
	vec3 p = o + a * VERTEX.y;
	vec3 c = cross(normalize(a), CAMERA_POSITION_WORLD - p);
	p += c / max(length(c), 0.0001) * VERTEX.x * l;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
	teinte = COLOR.rgb;
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = 1.0 - UV.y;                    // 0 à la queue, 1 à la tête
	float forme = smoothstep(0.0, 0.75, y) * smoothstep(1.0, 0.93, y);
	float w = mix(0.35, 1.0, forme);
	float coeur = smoothstep(0.26 * w, 0.08 * w, x) * forme;
	float gaine = pow(max(0.0, 1.0 - x / w), 2.2) * forme;
	ALBEDO = teinte * gaine * 1.5 + mix(teinte, vec3(1.0), 0.82) * coeur * 5.0;
}
