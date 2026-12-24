shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// Grains de poussière autour du chasseur, étirés par la vitesse : ils font sentir qu on avance.
uniform vec3 vit = vec3(0.0);
uniform float boite = 130.0;
varying float v;
varying float a;
void vertex() {
	vec3 g = MODEL_MATRIX[3].xyz;
	vec3 p = mod(g - CAMERA_POSITION_WORLD, boite) - boite * 0.5;
	float d = length(p);
	vec3 trait = vit * 0.016 + vec3(0.0, 0.02, 0.0);
	vec3 axe = normalize(trait);
	vec3 cote = normalize(cross(axe, p) + vec3(1e-5));
	float l = max(d * 0.0011, 0.010);
	vec3 w = p + trait * VERTEX.y + cote * VERTEX.x * l * 2.0;
	VERTEX = mat3(VIEW_MATRIX) * w;
	NORMAL = vec3(0.0, 0.0, 1.0);
	a = smoothstep(boite * 0.5, boite * 0.3, d) * smoothstep(6.0, 16.0, d);
	v = VERTEX.y;
}
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = UV.y * 2.0 - 1.0;
	ALBEDO = vec3(0.80, 0.76, 0.70);
	ALPHA = a * (1.0 - x * x) * (1.0 - y * y) * 0.34;
}
