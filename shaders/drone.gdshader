shader_type spatial;
// coque du drone : textures d origine, lumières (masque) teintées par la couleur de base, éclair rouge quand touché
uniform sampler2D alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_t : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int rough_ch = 1;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : source_color, filter_linear_mipmap, repeat_enable;
uniform float glow = 4.0;
instance uniform float hurt = 0.0;
instance uniform float power = 1.0;

void fragment() {
	vec3 c = texture(alb, UV).rgb;
	ALBEDO = c;
	vec4 r = texture(rough_t, UV);
	ROUGHNESS = rough_ch == 0 ? r.r : (rough_ch == 1 ? r.g : r.b);
	METALLIC = 0.1;
	NORMAL_MAP = texture(nrm, UV).rgb;
	float m = texture(mask, UV).r;
	EMISSION = c * m * glow * power + vec3(1.0, 0.25, 0.1) * hurt;
}
