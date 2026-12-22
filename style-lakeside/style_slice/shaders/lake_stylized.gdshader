shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, fog_disabled;

#include "res://style_slice/shaders/firewatch_fog.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

uniform vec3 shallow_color : source_color = vec3(0.245, 0.365, 0.435);
uniform vec3 deep_color : source_color = vec3(0.141, 0.243, 0.302);
uniform vec3 reflect_sky_color : source_color = vec3(0.290, 0.400, 0.471);
uniform vec3 reflect_warm_color : source_color = vec3(0.878, 0.545, 0.369);
uniform vec3 foam_color : source_color = vec3(0.76, 0.82, 0.85);
uniform vec3 cabin_glow_pos = vec3(0.0, 2.2, 0.0);
uniform vec3 cabin_glow_color : source_color = vec3(1.0, 0.698, 0.349);
uniform float cabin_glow_strength = 0.65;
uniform float foam_distance = 1.05;
uniform float wave_speed = 0.55;
uniform float wave_height = 0.055;

varying vec3 v_world_pos;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wpos.x * 0.34 + TIME * wave_speed * 1.15 + wpos.z * 0.18) * wave_height;
	float w2 = cos(wpos.z * 0.46 - TIME * wave_speed * 0.88 + wpos.x * 0.12) * wave_height * 0.6;
	VERTEX.y += w1 + w2;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Soft low-frequency stylized ripples (normal perturbation without noisy high-freq shimmer)
	vec2 uv1 = v_world_pos.xz * 0.22 + vec2(TIME * 0.032, TIME * 0.018);
	vec2 uv2 = v_world_pos.xz * 0.37 + vec2(-TIME * 0.025, TIME * 0.029);
	float n1 = fw_value_noise(uv1);
	float n2 = fw_value_noise(uv2);
	float dx = (fw_value_noise(uv1 + vec2(0.18, 0.0)) - n1) + (fw_value_noise(uv2 + vec2(0.18, 0.0)) - n2);
	float dz = (fw_value_noise(uv1 + vec2(0.0, 0.18)) - n1) + (fw_value_noise(uv2 + vec2(0.0, 0.18)) - n2);
	vec3 ripple_n = normalize(vec3(-dx * 0.18, 1.0, -dz * 0.18));

	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 view_vec = normalize(cam_pos - v_world_pos);
	float fresnel = pow(clamp(1.0 - max(dot(ripple_n, view_vec), 0.0), 0.0, 1.0), 3.2);

	// Depth-based shoreline softening & gentle foam edge
	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	float water_depth = max(0.0, (-view_scene.z) - (-VERTEX.z));

	vec3 water_col = mix(shallow_color, deep_color, smoothstep(0.25, 3.8, water_depth));

	// Low-contrast sky & warm horizon reflection
	vec3 sdir = normalize(fw_sun_dir);
	float sun_refl = pow(max(0.0, dot(reflect(-view_vec, ripple_n), sdir)), 22.0);
	vec3 refl_col = mix(reflect_sky_color, reflect_warm_color, clamp(sun_refl * 1.4 + fw_warm_amount * 0.25 * fresnel, 0.0, 0.9));
	water_col = mix(water_col, refl_col, clamp(fresnel * 0.58 + sun_refl * 0.45, 0.0, 0.72));

	// Subtle warm amber reflection ribbon from the lakeside cabin windows across the dark lake
	float dist_to_cabin_z = abs(v_world_pos.x - cabin_glow_pos.x);
	float ribbon = exp(-dist_to_cabin_z * dist_to_cabin_z / 18.0) * smoothstep(2.0, 12.0, -v_world_pos.z) * smoothstep(52.0, 16.0, -v_world_pos.z);
	float shimmer = 0.55 + 0.45 * sin(v_world_pos.z * 1.65 + n1 * 4.5 + TIME * 1.3);
	water_col += cabin_glow_color * ribbon * shimmer * cabin_glow_strength * 0.22;

	// Soft foam edge along shoreline and pier posts
	float shore_band = (1.0 - smoothstep(0.06, foam_distance, water_depth));
	float foam_break = smoothstep(0.32, 0.72, n1 * 0.65 + n2 * 0.35 + sin(water_depth * 6.0 - TIME * 1.1) * 0.14);
	float foam = shore_band * (0.45 + 0.55 * foam_break);
	water_col = mix(water_col, foam_color, clamp(foam * 0.52, 0.0, 0.62));

	water_col = apply_firewatch_fog(water_col, v_world_pos, cam_pos, 0.96);

	ALBEDO = water_col;
	ROUGHNESS = 0.36;
	METALLIC = 0.02;
	SPECULAR = 0.28;
	EMISSION = water_col * 0.16;
	ALPHA = clamp(smoothstep(0.02, 0.35, water_depth) * 0.92 + foam * 0.35, 0.55, 0.98);
}
