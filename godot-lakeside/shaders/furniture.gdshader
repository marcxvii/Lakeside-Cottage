shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D finish_map : filter_linear_mipmap_anisotropic;
uniform sampler2D cavity : hint_default_white, filter_linear_mipmap_anisotropic;
uniform bool walnut;
uniform bool linen;
uniform float repeat_rate = 1.0;
uniform float matte = 0.65;
uniform float metal = 0.0;
uniform float emission = 0.0;
uniform float weave = 0.0;
uniform float stain = 0.0;
uniform float backlight = 0.0;
instance uniform vec4 palette = vec4(0.0);
instance uniform float power = 1.0;

uniform bool record = false;
instance uniform float spin = 0.0;

void vertex() {
	if (record) {
		vec2 center = vec2(-0.04, 0.0);
		float c = cos(spin);
		float s = sin(spin);
		mat2 rotation = mat2(vec2(c, -s), vec2(s, c));
		VERTEX.xz = center + rotation * (VERTEX.xz - center);
		NORMAL.xz = rotation * NORMAL.xz;
	}
}

void fragment() {
	vec2 uv = UV * repeat_rate;
	vec3 grain_color = texture(grain, uv).rgb;
	float value = dot(COLOR.rgb, vec3(0.3, 0.6, 0.1));
	float coverage = palette.a * stain;
	vec3 dyed = palette.rgb * (0.48 + 1.1 * sqrt(value));
	vec3 base = mix(COLOR.rgb, dyed, coverage);
	ALBEDO = base * (0.68 + 0.96 * grain_color);
	if (walnut) {
		ALBEDO = base * (vec3(0.08) + 2.85 * pow(mix(grain_color, vec3(dot(grain_color, vec3(0.333))), 0.47), vec3(0.65)));
	}
	if (linen) {
		float yarn = dot(grain_color, vec3(0.33));
		ALBEDO = base * (0.30 + 0.82 * yarn);
	}
	AO = COLOR.a * texture(cavity, uv).r;
	ALBEDO *= mix(0.26, 1.0, AO);
	AO_LIGHT_AFFECT = 0.68;
	NORMAL_MAP = texture(relief, uv).rgb;
	NORMAL_MAP_DEPTH = 0.38 + 0.12 * weave;
	ROUGHNESS = clamp(matte + (texture(finish_map, uv).r - 0.5) * 0.32 - 0.06 * coverage, 0.16, 1.0);
	METALLIC = metal;
	RIM = weave * 0.024 + backlight * 0.18;
	RIM_TINT = 0.75;
	BACKLIGHT = base * backlight;
	EMISSION = base * emission * power;
}
