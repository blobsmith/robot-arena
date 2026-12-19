shader_type spatial;
render_mode unshaded;
// Planète vue de l'espace : carte de cratères calculée (assets/espace), grain de roche de près, lumière rasante du soleil.

uniform vec3 light_dir = vec3(0.84, 0.41, 0.36);
uniform float grey = 0.0;   // 1 = Lune ; 0 = Mars : ocre, régions sombres, calottes et voiles de poussière
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roche : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D roche_relief : filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 o;

void vertex() {
	o = VERTEX;
}

vec2 cote(vec2 g) {            // dérivée sans la couture de la longitude
	return vec2(g.x - round(g.x), g.y);
}

vec3 tri(sampler2D t, vec3 q, vec3 w) {
	return texture(t, q.zy).rgb * w.x + texture(t, q.xz).rgb * w.y + texture(t, q.xy).rgb * w.z;
}

void fragment() {
	vec3 n = normalize(o);
	vec2 uv = vec2(atan(n.x, n.z) / TAU + 0.5, acos(clamp(n.y, -1.0, 1.0)) / PI);
	vec2 gx = cote(dFdx(uv));
	vec2 gy = cote(dFdy(uv));
	vec3 c = textureGrad(couleur, uv, gx, gy).rgb;
	vec3 r = textureGrad(relief, uv, gx, gy).rgb * 2.0 - 1.0;
	vec3 est = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 nord = cross(n, est);
	// grain : deux tailles de roche, effacées au loin
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	float pres = 1.0 - smoothstep(600.0, 5200.0, length(VERTEX));
	vec3 g1 = tri(roche_relief, o / 620.0, w) * 2.0 - 1.0;
	vec3 g2 = tri(roche_relief, o / 170.0 + 0.3, w) * 2.0 - 1.0;
	vec2 gr = (g1.xy * 0.55 + g2.xy * 0.4) * pres;
	float tache = dot(tri(roche, o / 900.0, w), vec3(0.333));
	float force = mix(0.55, 1.0, grey);
	vec3 no = normalize(n * max(r.z, 0.2) + est * (r.x * force + gr.x) + nord * (r.y * force + gr.y));
	c *= mix(1.0, 0.55 + 1.1 * tache, 0.6);
	if (grey < 0.5) {
		float v = dot(c, vec3(0.333));
		float a = texture(bruit, n.xy * 1.3 + n.z * 0.4).r * 0.6 + texture(bruit, n.zy * 3.1).r * 0.4;
		c = mix(vec3(0.17, 0.055, 0.025), vec3(0.62, 0.27, 0.11), smoothstep(0.05, 0.42, v + (a - 0.5) * 0.35));
		c = mix(c, vec3(0.85, 0.83, 0.82), smoothstep(0.84, 0.88, abs(n.y) + (a - 0.5) * 0.2));
		float voile = smoothstep(0.52, 0.75, texture(bruit, vec2(uv.x * 4.0, uv.y * 6.0 + a * 0.4)).r);
		c = mix(c, vec3(0.75, 0.48, 0.3), voile * 0.45);
		no = normalize(mix(no, n, voile * 0.5));
	}
	vec3 wn = normalize(mat3(MODEL_MATRIX) * no);
	vec3 ws = normalize(mat3(MODEL_MATRIX) * n);
	vec3 s = normalize(light_dir);
	float l = max(dot(wn, s), 0.0) * smoothstep(-0.05, 0.12, dot(ws, s));
	ALBEDO = c * (0.006 + 1.75 * l);
}
