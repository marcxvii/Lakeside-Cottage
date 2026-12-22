shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;

#include "res://style_slice/shaders/firewatch_fog.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(0.42, 0.306, 0.216, 1.0);
uniform vec4 secondary_tint : source_color = vec4(0.35, 0.26, 0.19, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.84;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float grain_scale = 2.4;
uniform float grain_strength : hint_range(0.0, 0.35) = 0.075;
uniform float stretch_y = 1.0;
uniform float fog_bias = 1.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float dirty_amount : hint_range(0.0, 1.0) = 0.0;
uniform float paint_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dirty_color : source_color = vec4(0.30, 0.25, 0.20, 1.0);
uniform bool use_vertex_terrain = false;
uniform vec4 path_color : source_color = vec4(0.353, 0.302, 0.263, 1.0);
uniform vec4 rock_color : source_color = vec4(0.431, 0.408, 0.373, 1.0);
uniform vec4 grass_color : source_color = vec4(0.176, 0.290, 0.243, 1.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_col;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR;
}

void fragment() {
	// Low-frequency painterly grain / broad brush stroke (no harsh photoreal micro-bump)
	vec2 p = vec2(v_world_pos.x + v_world_pos.z * 0.72, v_world_pos.y * stretch_y);
	if (use_vertex_terrain) {
		p = v_world_pos.xz;
	}
	float n_broad = fw_value_noise(p * grain_scale);
	float n_soft = fw_value_noise(p * grain_scale * 2.15 + vec2(3.7, 9.1));
	float brush = mix(n_broad, n_soft, 0.35);

	vec3 col = mix(albedo_color.rgb, secondary_tint.rgb, clamp((brush - 0.32) * grain_strength * 5.2, 0.0, 0.65));

	if (use_vertex_terrain) {
		vec3 floor_col = mix(albedo_color.rgb, grass_color.rgb, smoothstep(0.25, 0.78, n_broad));
		floor_col = mix(floor_col, rock_color.rgb, clamp(v_vert_col.g, 0.0, 1.0));
		floor_col = mix(floor_col, path_color.rgb, clamp(v_vert_col.r, 0.0, 1.0));
		floor_col *= mix(0.88, 1.08, brush);
		col = floor_col;
	}

	// Subtle ground-contact / vertical AO feel on downward & lower-edge parts
	float up_factor = clamp(v_world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	col *= mix(0.92, 1.04, up_factor);

	// Optional stylized grime patches for the interactive renovation test wall
	// Uses smooth C-infinity domain-warped trig FBM (zero grid/cell seams possible on any GPU)
	if (dirty_amount > 0.001) {
		vec2 wuv = abs(v_world_normal.x) > 0.5 ? vec2(v_world_pos.z, v_world_pos.y) : v_world_pos.xy;
		vec2 q = wuv;
		// Gentle domain warp so blotches curve organically like real damp soot & scuffs
		q += vec2(
			sin(wuv.y * 2.1 + wuv.x * 0.9) * 0.34 + cos(wuv.y * 4.3 - wuv.x * 2.7) * 0.14,
			cos(wuv.x * 1.9 - wuv.y * 1.1) * 0.32 + sin(wuv.x * 3.8 + wuv.y * 2.5) * 0.15
		);
		float n1 = sin(q.x * 2.15 + 0.6) * cos(q.y * 1.85 - 0.4);
		float n2 = sin((q.x * 0.80 - q.y * 0.60) * 4.10 + 1.9) * cos((q.x * 0.60 + q.y * 0.80) * 3.75 - 1.1);
		float n3 = sin((q.x * 0.54 + q.y * 0.84) * 7.60 - 0.7) * sin((q.x * 0.84 - q.y * 0.54) * 6.90 + 2.3);
		float drip = 0.5 + 0.5 * sin(q.x * 5.8 + sin(q.y * 2.4) * 0.9) * cos(q.x * 2.7 - 0.5);
		float height_bias = smoothstep(3.05, 0.50, wuv.y);
		float fbm = 0.50 + n1 * 0.28 + n2 * 0.16 + n3 * 0.08 + (drip - 0.5) * 0.12;
		float blotch = smoothstep(0.56, 0.80, fbm) * (0.45 + 0.68 * height_bias);
		float low_scuff = smoothstep(1.05, 0.48, wuv.y) * smoothstep(0.42, 0.74, fbm + 0.08);
		float smudge = clamp(max(blotch, low_scuff * 0.78) * dirty_amount, 0.0, 0.86);
		col = mix(col, dirty_color.rgb, smudge);
	}

	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	float dist = length(v_world_pos - cam_pos);
	float fog_mix = clamp(smoothstep(fw_near_dist, fw_far_dist, dist) * fw_fog_strength * fog_bias, 0.0, 0.90);
	vec3 fogged = apply_firewatch_fog(col, v_world_pos, cam_pos, fog_bias);

	ALBEDO = mix(col, fogged, 0.62);
	ROUGHNESS = clamp(roughness_val + (brush - 0.5) * 0.08 + dirty_amount * 0.1, 0.12, 1.0);
	METALLIC = metallic_val;
	EMISSION = emission_color * emission_energy + fogged * fog_mix * 0.52;
}

void light() {
	// Keep shading smooth and painterly without harsh high-contrast clipping
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float wrapped = smoothstep(-0.08, 0.88, ndl);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * ATTENUATION * mix(ndl, wrapped, 0.32);
	vec3 h = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, h), 0.0), mix(18.0, 72.0, 1.0 - ROUGHNESS));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec * 0.12 * (1.0 - ROUGHNESS);
}
