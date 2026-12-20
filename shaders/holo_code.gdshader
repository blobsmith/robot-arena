shader_type spatial;
// Hologramme du code : toujours tourné vers la caméra (vertical), fines lignes de balayage, léger scintillement.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D image : source_color, filter_linear, repeat_disable;
uniform float ouverture = 1.0;      // 0 = replié en une ligne, 1 = ouvert

uniform float demi_h = 0.87;

void vertex() {
	// grandit avec la distance (jusqu à 2,4 fois) pour rester lisible, en gardant le bas à sa place
	float g = clamp(distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz) / 9.0, 1.0, 2.4);
	VERTEX.y *= max(ouverture, 0.01);
	VERTEX.xy *= g;
	VERTEX.y += (g - 1.0) * demi_h;
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(x, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	// moyenne sur la surface du pixel : les chiffres restent nets de loin
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec4 c = vec4(0.0);
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++) {
			vec4 e = texture(image, UV + dx * (float(i) - 1.5) * 0.25 + dy * (float(j) - 1.5) * 0.25);
			c += vec4(e.rgb * e.a, e.a);
		}
	c = vec4(c.rgb / max(c.a, 0.001), c.a / 16.0);
	float l = 0.93 + 0.07 * sin((UV.y * 90.0 - TIME * 3.0) * 6.2832);
	float balai = smoothstep(0.06, 0.0, abs(fract(TIME * 0.22) * 1.4 - 0.2 - UV.y));
	ALBEDO = c.rgb * l * 1.25 + vec3(0.10, 0.20, 0.28) * balai;
	ALPHA = c.a * (0.97 + 0.03 * sin(TIME * 31.0)) * smoothstep(0.0, 0.15, ouverture);
}
