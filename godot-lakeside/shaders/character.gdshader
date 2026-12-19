shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D finish_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_grain = false;
uniform bool use_relief = false;
uniform bool use_finish = false;
uniform float repeat_rate = 4.0;
uniform float grain_strength = 0.4;
uniform float relief_depth = 0.35;
uniform float matte = 0.86;
uniform float metal = 0.0;
uniform float emission = 0.0;
uniform float sheen = 0.0;
uniform float fuzz = 0.0;
uniform float ao_strength = 1.0;

void fragment() {
	vec2 uv = UV * repeat_rate;
	vec3 base = COLOR.rgb;
	if (use_grain) {
		vec3 g = texture(grain, uv).rgb;
		base *= mix(vec3(1.0), 0.52 + 1.12 * g, grain_strength);
	}
	float ao = mix(1.0, COLOR.a, ao_strength);
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
	ALBEDO = base * mix(0.42, 1.0, ao);
	if (use_relief) {
		NORMAL_MAP = texture(relief, uv).rgb;
		NORMAL_MAP_DEPTH = relief_depth;
	}
	float rough = matte;
	if (use_finish) {
		rough = clamp(matte + (texture(finish_map, uv).r - 0.5) * 0.3, 0.1, 1.0);
	}
	ROUGHNESS = rough;
	METALLIC = metal;
	RIM = sheen;
	RIM_TINT = 0.72;
	EMISSION = base * emission;
	if (fuzz > 0.0) {
		BACKLIGHT = base * fuzz;
	}
}
