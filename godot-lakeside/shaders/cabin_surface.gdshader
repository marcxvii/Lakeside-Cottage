shader_type spatial;

// Keep every finish in the same metric coordinates across adjacent courses.
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : hint_default_white, repeat_enable;
uniform vec4 tint : source_color;
uniform bool slate = false;
uniform float rain = 0.0;
uniform vec3 interior_origin = vec3(0.0);
uniform vec3 interior_right = vec3(1.0, 0.0, 0.0);
uniform vec3 interior_forward = vec3(0.0, 0.0, 1.0);
uniform vec3 interior_half = vec3(3.2, 1.45, 2.6);
uniform float interior_floor_y = 0.35;
uniform float interior_wear = 1.0;
varying vec3 local_pos;
varying vec3 world_normal;

void vertex() {
	local_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec2 uv = UV * (slate ? 0.51 : 0.46);
	vec3 base = texture(base_map, uv).rgb * tint.rgb;
	float grain = texture(rough_map, uv).r;
	float exposed = slate ? max(n.y, 0.0) : smoothstep(2.35, 2.58, dot(n.xz, local_pos.xz));
	float fade = max(dot(n, normalize(vec3(0.36, 0.52, 0.78))), 0.0) * exposed;
	vec2 runoff = slate ? local_pos.zx : vec2(local_pos.x + local_pos.z, local_pos.y);
	float streak = texture(rough_map, runoff * vec2(1.3, 0.085)).r;
	float damp = exposed * (0.65 + 0.35 * streak);
	base = mix(base, vec3(0.56, 0.46, 0.34), 0.085 * fade);
	// Interior wall weathering: warm patina near the skirting, faint vertical
	// run-off streaks and corner grime so indoor walls don't read as new.
	if (!slate && interior_wear > 0.0) {
		vec3 rel = local_pos - interior_origin;
		vec3 lp = vec3(dot(rel, interior_right), rel.y, dot(rel, interior_forward));
		if (abs(lp.x) < interior_half.x && abs(lp.z) < interior_half.z) {
			float above_floor = local_pos.y - interior_floor_y;
			float near_floor = 1.0 - smoothstep(0.0, 0.55, above_floor);
			float corner = smoothstep(1.85, interior_half.x, abs(lp.x)) + smoothstep(1.45, interior_half.z, abs(lp.z));
			float streak_v = texture(rough_map, vec2(lp.x * 0.31 + lp.z * 0.31, lp.y * 0.055)).r;
			float patina = clamp(near_floor * (0.45 + 0.55 * streak_v) + corner * 0.18, 0.0, 1.0) * interior_wear;
			base = mix(base, base * vec3(0.74, 0.68, 0.62), patina * 0.6);
			base *= 1.0 - smoothstep(0.55, 0.95, streak_v) * 0.06 * interior_wear;
		}
	}
	if (slate) {
		float moss = smoothstep(0.42, 0.76, grain * texture(rough_map, uv * 0.42).r) * smoothstep(1.4, 3.7, abs(local_pos.x));
		base = mix(base, vec3(0.095, 0.13, 0.042), moss * exposed * 0.48);
	}
	ALBEDO = base * (1.0 - damp * (0.12 * streak + 0.34 * rain));
	ROUGHNESS = mix(clamp(grain, 0.42, 0.94), 0.24, damp * rain);
	NORMAL_MAP = texture(normal_map, uv).rgb;
	NORMAL_MAP_DEPTH = 0.8;
}
